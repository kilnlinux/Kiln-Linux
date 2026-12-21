// Package modules loads declarative module definitions and plans enable/disable
// transactions. It is pure: no pacman or systemctl calls happen here, so the
// CLI and future GUI share one planner and the planner is testable.
package modules

import (
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"slices"
	"sort"
	"strings"

	"github.com/BurntSushi/toml"
)

type Module struct {
	Module struct {
		ID          string `toml:"id"`
		Name        string `toml:"name"`
		Description string `toml:"description"`
	} `toml:"Module"`
	Packages struct {
		Required []string `toml:"required"`
		Optional []string `toml:"optional"`
	} `toml:"Packages"`
	Services struct {
		Enable []string `toml:"enable"`
	} `toml:"Services"`
	Dependencies struct {
		Modules []string `toml:"modules"`
	} `toml:"Dependencies"`
	Conflicts struct {
		Modules []string `toml:"modules"`
	} `toml:"Conflicts"`
	Validation struct {
		Paths []string `toml:"paths"` // must exist after enable
	} `toml:"Validation"`
}

func (m *Module) ID() string { return m.Module.ID }

// Protected packages are never removed by a module transaction, whoever installed them.
var Protected = []string{
	"base", "linux", "linux-lts", "linux-firmware", "systemd", "pacman", "sudo",
	"polkit", "networkmanager", "limine", "mkinitcpio", "btrfs-progs", "snapper",
	"plasma-desktop", "plasma-workspace", "kwin", "sddm", "pipewire", "wireplumber", "dbus",
}

// Load reads every *.toml in dir and checks the set is self-consistent.
func Load(dir string) (map[string]*Module, error) {
	files, err := filepath.Glob(filepath.Join(dir, "*.toml"))
	if err != nil {
		return nil, err
	}
	if len(files) == 0 {
		return nil, fmt.Errorf("no module definitions found in %s", dir)
	}
	set := map[string]*Module{}
	for _, f := range files {
		var m Module
		md, err := toml.DecodeFile(f, &m)
		if err != nil {
			return nil, fmt.Errorf("%s: %w", f, err)
		}
		if und := md.Undecoded(); len(und) > 0 {
			return nil, fmt.Errorf("%s: unknown keys %v", f, und)
		}
		id := m.ID()
		if id == "" || m.Module.Name == "" {
			return nil, fmt.Errorf("%s: [Module] id and name are required", f)
		}
		if want := strings.TrimSuffix(filepath.Base(f), ".toml"); id != want {
			return nil, fmt.Errorf("%s: id %q must match file name %q", f, id, want)
		}
		set[id] = &m
	}
	return set, check(set)
}

func check(set map[string]*Module) error {
	var errs []error
	for id, m := range set {
		for _, d := range m.Dependencies.Modules {
			if set[d] == nil {
				errs = append(errs, fmt.Errorf("%s: depends on unknown module %q", id, d))
			}
		}
		for _, c := range m.Conflicts.Modules {
			if set[c] == nil {
				errs = append(errs, fmt.Errorf("%s: conflicts with unknown module %q", id, c))
			}
		}
	}
	if len(errs) > 0 {
		return errors.Join(errs...)
	}
	for id := range set {
		if _, err := depOrder(set, id); err != nil {
			return err
		}
	}
	return nil
}

// depOrder returns id and its transitive dependencies, dependencies first.
func depOrder(set map[string]*Module, id string) ([]string, error) {
	var out []string
	state := map[string]int{} // 1 visiting, 2 done
	var visit func(string, []string) error
	visit = func(n string, path []string) error {
		switch state[n] {
		case 1:
			return fmt.Errorf("dependency cycle: %s", strings.Join(append(path, n), " -> "))
		case 2:
			return nil
		}
		state[n] = 1
		for _, d := range set[n].Dependencies.Modules {
			if err := visit(d, append(path, n)); err != nil {
				return err
			}
		}
		state[n] = 2
		out = append(out, n)
		return nil
	}
	return out, visit(id, nil)
}

// State is what the system has enabled, persisted by the caller.
type State struct {
	// Enabled maps module id to the packages that module installed itself
	// (were absent before). Only those are ever candidates for removal.
	Enabled map[string][]string `json:"enabled"`
}

type EnablePlan struct {
	Modules  []string `json:"modules"`  // to enable, dependencies first
	Install  []string `json:"install"`  // packages not yet installed
	Present  []string `json:"present"`  // already installed, left untouched
	Services []string `json:"services"` // to enable
}

// PlanEnable resolves dependencies and conflicts. installed is the current
// package set (pacman -Qq).
func PlanEnable(set map[string]*Module, st State, id string, installed map[string]bool, withOptional bool) (*EnablePlan, error) {
	if set[id] == nil {
		return nil, fmt.Errorf("unknown module %q (see: kilnctl module list)", id)
	}
	order, err := depOrder(set, id)
	if err != nil {
		return nil, err
	}
	p := &EnablePlan{}
	seen := map[string]bool{}
	for _, mid := range order {
		if _, on := st.Enabled[mid]; on {
			continue
		}
		m := set[mid]
		for _, c := range m.Conflicts.Modules {
			if _, on := st.Enabled[c]; on || slices.Contains(order, c) {
				return nil, fmt.Errorf("module %q conflicts with %q; disable %q first", mid, c, c)
			}
		}
		// Conflicts may be declared on one side only.
		for on := range st.Enabled {
			if slices.Contains(set[on].Conflicts.Modules, mid) {
				return nil, fmt.Errorf("module %q conflicts with enabled module %q; disable %q first", mid, on, on)
			}
		}
		p.Modules = append(p.Modules, mid)
		pk := m.Packages.Required
		if withOptional {
			pk = append(slices.Clone(pk), m.Packages.Optional...)
		}
		for _, name := range pk {
			if seen[name] {
				continue
			}
			seen[name] = true
			if installed[name] {
				p.Present = append(p.Present, name)
			} else {
				p.Install = append(p.Install, name)
			}
		}
		p.Services = append(p.Services, m.Services.Enable...)
	}
	if len(p.Modules) == 0 {
		return nil, fmt.Errorf("module %q is already enabled", id)
	}
	return p, nil
}

type DisablePlan struct {
	Module string   `json:"module"`
	Remove []string `json:"remove"` // packages this module installed and nobody else needs
	Keep   []string `json:"keep"`   // owned but kept: protected, needed by another enabled module, or required by another installed package
	// shortcut: kept packages are not handed over to the module that needs them, so they
	// stay installed after that module is disabled too; track shared ownership if users complain.
	Services []string `json:"services"` // to disable: not used by another enabled module
}

// PlanDisable refuses if another enabled module depends on id. It never plans
// removal of packages the module did not install itself.
func PlanDisable(set map[string]*Module, st State, id string) (*DisablePlan, error) {
	owned, on := st.Enabled[id]
	if !on {
		return nil, fmt.Errorf("module %q is not enabled", id)
	}
	needed := map[string]bool{}
	svcNeeded := map[string]bool{}
	var dependents []string
	for other := range st.Enabled {
		if other == id {
			continue
		}
		m := set[other]
		if m == nil {
			continue // definition removed; its packages stay owned by it in state
		}
		if order, _ := depOrder(set, other); slices.Contains(order, id) {
			dependents = append(dependents, other)
		}
		for _, p := range append(slices.Clone(m.Packages.Required), m.Packages.Optional...) {
			needed[p] = true
		}
		for _, p := range st.Enabled[other] {
			needed[p] = true
		}
		for _, s := range m.Services.Enable {
			svcNeeded[s] = true
		}
	}
	if len(dependents) > 0 {
		sort.Strings(dependents)
		return nil, fmt.Errorf("cannot disable %q: required by enabled module(s) %s", id, strings.Join(dependents, ", "))
	}
	p := &DisablePlan{Module: id}
	for _, pkg := range owned {
		if needed[pkg] || slices.Contains(Protected, pkg) {
			p.Keep = append(p.Keep, pkg)
		} else {
			p.Remove = append(p.Remove, pkg)
		}
	}
	if m := set[id]; m != nil {
		for _, s := range m.Services.Enable {
			if !svcNeeded[s] {
				p.Services = append(p.Services, s)
			}
		}
	}
	return p, nil
}

// KeepRequired moves to Keep every package in Remove that some installed
// package outside Remove still depends on (requiredBy is pacman's "Required
// By"), because pacman -Rs refuses the whole transaction if one target is
// still required. Packages already gone are dropped, since pacman also
// refuses unknown targets. Repeats until stable: keeping one package keeps
// what it depends on too.
func (p *DisablePlan) KeepRequired(installed map[string]bool, requiredBy map[string][]string) {
	remove := map[string]bool{}
	for _, pkg := range p.Remove {
		if installed[pkg] {
			remove[pkg] = true
		}
	}
	for changed := true; changed; {
		changed = false
		for pkg := range remove {
			for _, r := range requiredBy[pkg] {
				if !remove[r] {
					delete(remove, pkg)
					p.Keep = append(p.Keep, pkg)
					changed = true
					break
				}
			}
		}
	}
	p.Remove = slices.DeleteFunc(p.Remove, func(pkg string) bool { return !remove[pkg] })
	sort.Strings(p.Keep)
}

// MissingPaths returns validation paths that do not exist.
func (m *Module) MissingPaths() []string {
	var miss []string
	for _, p := range m.Validation.Paths {
		if _, err := os.Stat(p); err != nil {
			miss = append(miss, p)
		}
	}
	return miss
}
