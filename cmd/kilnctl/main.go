// kilnctl: the distribution's system tool. Temporary name, see branding/.
package main

import (
	"bufio"
	"encoding/json"
	"errors"
	"flag"
	"fmt"
	"os"
	"os/exec"
	"slices"
	"sort"
	"strings"

	"kiln/internal/apps"
	"kiln/internal/kernels"
	"kiln/internal/modules"
	"kiln/internal/profiles"
	"kiln/internal/system"
)

// Exit codes.
const (
	exitOK      = 0
	exitError   = 1
	exitUsage   = 2
	exitRefused = 3 // plan rejected: conflict, dependency, not root, user said no
)

var (
	jsonOut    bool
	dryRun     bool
	assumeYes  bool
	optional   bool
	modulesDir = "/usr/share/kiln/modules"
	statePath  = "/var/lib/kiln/modules.json"
	appsPath   = "/usr/share/kiln/apps.toml"
)

type refused struct{ error }

const usage = `Usage: kilnctl [flags] <command>

Commands:
  info                       system summary
  doctor                     check packages, services, mounts and boot files
  module list                all modules and whether enabled
  module show <id>           module definition
  module status              enabled modules and validation results
  module enable <id>         enable a module and its dependencies
  module disable <id>        disable a module, removing only packages it installed
  app list                   curated apps and whether installed
  app install|remove <id>    install or remove a curated app
  kernel list                managed kernels, installed and running
  kernel install|remove <k>  linux, linux-lts, linux-zen, linux-hardened
  update history             last 100 package changes
  update check               pending upgrades (no root needed)
  update apply               full system upgrade (pacman -Syu)
  profile list               power profiles and which is active
  profile set <name>         powersave, balanced or performance (no root needed)

Flags:
`

func main() {
	fs := flag.NewFlagSet("kilnctl", flag.ContinueOnError)
	fs.BoolVar(&jsonOut, "json", false, "machine-readable JSON output")
	fs.BoolVar(&dryRun, "dry-run", false, "show the plan, change nothing")
	fs.BoolVar(&assumeYes, "yes", false, "do not ask for confirmation")
	fs.BoolVar(&optional, "optional", false, "with enable: also install optional packages")
	fs.StringVar(&modulesDir, "modules-dir", modulesDir, "module definition directory")
	fs.StringVar(&statePath, "state", statePath, "module state file")
	fs.StringVar(&appsPath, "apps", appsPath, "curated app list")
	fs.Usage = func() { fmt.Fprint(os.Stderr, usage); fs.PrintDefaults() }
	if err := fs.Parse(os.Args[1:]); err != nil {
		os.Exit(exitUsage)
	}
	var err error
	// Under pkexec the caller is not trusted with paths: their own module or
	// app files, or a state path, would let them steer what root does.
	if os.Getenv("PKEXEC_UID") != "" {
		fs.Visit(func(f *flag.Flag) {
			if f.Name == "modules-dir" || f.Name == "state" || f.Name == "apps" {
				err = refused{fmt.Errorf("--%s is not allowed through pkexec", f.Name)}
			}
		})
	}
	if err == nil {
		err = dispatch(fs.Args())
	}
	var r refused
	switch {
	case err == nil:
		os.Exit(exitOK)
	case errors.Is(err, flag.ErrHelp):
		fs.Usage()
		os.Exit(exitUsage)
	case errors.As(err, &r):
		fmt.Fprintln(os.Stderr, "kilnctl:", err)
		os.Exit(exitRefused)
	default:
		fmt.Fprintln(os.Stderr, "kilnctl:", err)
		os.Exit(exitError)
	}
}

func dispatch(args []string) error {
	if len(args) == 0 {
		return flag.ErrHelp
	}
	switch args[0] {
	case "doctor":
		if len(args) != 1 {
			return flag.ErrHelp
		}
		return doctor()
	case "info":
		return info()
	case "app":
		return appCmd(args[1:])
	case "kernel":
		return kernelCmd(args[1:])
	case "update":
		return updateCmd(args[1:])
	case "profile":
		return profileCmd(args[1:])
	case "module":
		if len(args) < 2 {
			return flag.ErrHelp
		}
		set, err := modules.Load(modulesDir)
		if err != nil {
			return err
		}
		var st modules.State
		if err := system.LoadState(statePath, &st); err != nil {
			return fmt.Errorf("reading %s: %w", statePath, err)
		}
		if st.Enabled == nil {
			st.Enabled = map[string][]string{}
		}
		switch {
		case args[1] == "list" && len(args) == 2:
			return moduleList(set, st)
		case args[1] == "status" && len(args) == 2:
			return moduleStatus(set, st)
		case args[1] == "show" && len(args) == 3:
			m := set[args[2]]
			if m == nil {
				return fmt.Errorf("unknown module %q", args[2])
			}
			return emit(m, func() { printModule(m) })
		case args[1] == "enable" && len(args) == 3:
			return moduleEnable(set, st, args[2])
		case args[1] == "disable" && len(args) == 3:
			return moduleDisable(set, st, args[2])
		}
	}
	return flag.ErrHelp
}

// emit prints v as JSON with --json, otherwise calls human.
func emit(v any, human func()) error {
	if jsonOut {
		enc := json.NewEncoder(os.Stdout)
		enc.SetIndent("", "  ")
		return enc.Encode(v)
	}
	human()
	return nil
}

func info() error {
	i := system.ReadInfo()
	return emit(i, func() {
		fmt.Printf("OS:      %s\nKernel:  %s\nCPU:     %s\nMemory:  %s available of %s\nUptime:  %s\n",
			i.OS, i.Kernel, i.CPU, human(i.MemAvail), human(i.MemTotal), i.Uptime)
	})
}

func sortedIDs(set map[string]*modules.Module) []string {
	ids := make([]string, 0, len(set))
	for id := range set {
		ids = append(ids, id)
	}
	sort.Strings(ids)
	return ids
}

func moduleList(set map[string]*modules.Module, st modules.State) error {
	type row struct {
		ID          string `json:"id"`
		Name        string `json:"name"`
		Description string `json:"description"`
		Enabled     bool   `json:"enabled"`
	}
	var rows []row
	for _, id := range sortedIDs(set) {
		_, on := st.Enabled[id]
		rows = append(rows, row{id, set[id].Module.Name, set[id].Module.Description, on && !st.Pending[id]})
	}
	return emit(rows, func() {
		for _, r := range rows {
			mark := " "
			if r.Enabled {
				mark = "*"
			}
			fmt.Printf("%s %-16s %s\n", mark, r.ID, r.Description)
		}
		fmt.Println("\n* enabled")
	})
}

func moduleStatus(set map[string]*modules.Module, st modules.State) error {
	type row struct {
		ID      string   `json:"id"`
		Missing []string `json:"missing_paths"`
	}
	var rows []row
	ids := make([]string, 0, len(st.Enabled))
	for id := range st.Enabled {
		ids = append(ids, id)
	}
	sort.Strings(ids)
	for _, id := range ids {
		r := row{ID: id}
		if m := set[id]; m != nil {
			r.Missing = m.MissingPaths()
		} else {
			r.Missing = []string{"(module definition no longer exists)"}
		}
		if st.Pending[id] {
			r.Missing = append(r.Missing, "completed activation (retry module enable)")
		}
		rows = append(rows, r)
	}
	return emit(rows, func() {
		if len(rows) == 0 {
			fmt.Println("No modules enabled.")
		}
		for _, r := range rows {
			if len(r.Missing) == 0 {
				fmt.Printf("ok      %s\n", r.ID)
			} else {
				fmt.Printf("BROKEN  %s: missing %s\n", r.ID, strings.Join(r.Missing, ", "))
			}
		}
	})
}

func printModule(m *modules.Module) {
	fmt.Printf("%s (%s)\n%s\n", m.Module.Name, m.ID(), m.Module.Description)
	line := func(k string, v []string) {
		if len(v) > 0 {
			fmt.Printf("  %-12s %s\n", k+":", strings.Join(v, " "))
		}
	}
	line("packages", m.Packages.Required)
	line("optional", m.Packages.Optional)
	line("services", m.Services.Enable)
	line("depends on", m.Dependencies.Modules)
	line("conflicts", m.Conflicts.Modules)
}

// preflight is shared by enable and disable before anything changes.
func preflight() error {
	if dryRun {
		return nil
	}
	if os.Geteuid() != 0 {
		return refused{errors.New("this changes the system; run with sudo, or add --dry-run to preview")}
	}
	if system.PacmanLocked() {
		return refused{errors.New("pacman database is locked (/var/lib/pacman/db.lck): another package operation is running")}
	}
	return nil
}

func confirm() error {
	if dryRun || assumeYes {
		return nil
	}
	fmt.Fprint(os.Stderr, "Proceed? [y/N] ")
	ans, _ := bufio.NewReader(os.Stdin).ReadString('\n')
	if a := strings.ToLower(strings.TrimSpace(ans)); a != "y" && a != "yes" {
		return refused{errors.New("aborted, nothing changed")}
	}
	return nil
}

func moduleEnable(set map[string]*modules.Module, st modules.State, id string) error {
	installed, err := system.Installed()
	if err != nil {
		return err
	}
	plan, err := modules.PlanEnable(set, st, id, installed, optional)
	if err != nil {
		return refused{err}
	}
	resolved, download, err := system.ResolveInstall(plan.Install)
	if err != nil {
		return refused{fmt.Errorf("%w\n(a package may be in a repository that is not enabled, e.g. [multilib])", err)}
	}
	size, err := system.InstalledSize(resolved)
	if err != nil {
		return refused{err}
	}
	out := struct {
		*modules.EnablePlan
		DownloadSize  int64 `json:"download_size_bytes"`
		InstalledSize int64 `json:"installed_size_bytes"`
		DryRun        bool  `json:"dry_run"`
	}{plan, download, size, dryRun}
	if err := emit(out, func() {
		fmt.Printf("Enable modules: %s\n", strings.Join(plan.Modules, ", "))
		fmt.Printf("Install:        %s\n", orNone(plan.Install))
		fmt.Printf("Already there:  %s (never removed by kilnctl)\n", orNone(plan.Present))
		fmt.Printf("Services:       %s\n", orNone(plan.Services))
		fmt.Printf("With dependencies: %s download, about %s installed (excluding system updates)\n", human(download), human(size))
		fmt.Println("Note: installing runs a full system upgrade (pacman -Syu), as Arch requires.")
	}); err != nil {
		return err
	}
	if dryRun {
		return nil
	}
	if err := preflight(); err != nil {
		return err
	}
	if err := confirm(); err != nil {
		return err
	}
	if err := system.Install(plan.Install); err != nil {
		return err
	}
	// Record ownership right after install, before services, so a service
	// failure never loses track of what we installed.
	now, err := system.Installed()
	if err != nil {
		return err
	}
	if st.Pending == nil {
		st.Pending = map[string]bool{}
	}
	for _, mid := range plan.Modules {
		owned := st.Enabled[mid]
		st.Pending[mid] = true
		for _, p := range set[mid].Packages.Required {
			if !installed[p] && now[p] && !slices.Contains(owned, p) {
				owned = append(owned, p)
			}
		}
		if optional {
			for _, p := range set[mid].Packages.Optional {
				if !installed[p] && now[p] && !slices.Contains(owned, p) {
					owned = append(owned, p)
				}
			}
		}
		for _, p := range owned {
			installed[p] = true // a package is owned by the first module in the plan that lists it
		}
		st.Enabled[mid] = owned
	}
	if err := system.SaveState(statePath, st); err != nil {
		return fmt.Errorf("packages installed but state not saved: %w", err)
	}
	if err := activateModules(set, st, plan); err != nil {
		return fmt.Errorf("activation incomplete, retry module enable %s: %w", id, err)
	}
	if !jsonOut {
		fmt.Println("Done.")
	}
	return nil
}

func activateModules(set map[string]*modules.Module, st modules.State, plan *modules.EnablePlan) error {
	enable, start, err := system.ServiceChanges(plan.Services, true)
	if err != nil {
		return err
	}
	if st.EnabledUnits == nil {
		st.EnabledUnits = map[string]bool{}
	}
	if st.Started == nil {
		st.Started = map[string]bool{}
	}
	for _, unit := range enable {
		st.EnabledUnits[unit] = true
	}
	for _, unit := range start {
		st.Started[unit] = true
	}
	if len(enable)+len(start) > 0 {
		if err := system.SaveState(statePath, st); err != nil {
			return err
		}
	}
	if err := system.Services("enable", enable); err != nil {
		return err
	}
	if err := system.Services("start", start); err != nil {
		return err
	}
	for _, mid := range plan.Modules {
		if miss := set[mid].MissingPaths(); len(miss) > 0 {
			return fmt.Errorf("module %s validation failed: missing %s", mid, strings.Join(miss, ", "))
		}
		delete(st.Pending, mid)
	}
	return system.SaveState(statePath, st)
}

func moduleDisable(set map[string]*modules.Module, st modules.State, id string) error {
	plan, err := modules.PlanDisable(set, st, id)
	if err != nil {
		return refused{err}
	}
	out := struct {
		*modules.DisablePlan
		DryRun bool `json:"dry_run"`
	}{plan, dryRun}
	if err := emit(out, func() {
		fmt.Printf("Disable module: %s\n", id)
		fmt.Printf("Remove:         %s\n", orNone(plan.Remove))
		fmt.Printf("Keep:           %s (protected or used by another module)\n", orNone(plan.Keep))
		fmt.Printf("Disable units:  %s\n", orNone(plan.Disable))
		fmt.Printf("Stop services:  %s\n", orNone(plan.Services))
		fmt.Println("Packages you had before enabling this module are never removed.")
	}); err != nil {
		return err
	}
	if dryRun {
		return nil
	}
	if err := preflight(); err != nil {
		return err
	}
	if err := confirm(); err != nil {
		return err
	}
	if err := system.RemoveModule(plan.Remove, plan.Disable, plan.Services); err != nil {
		return err
	}
	plan.Commit(st)
	return system.SaveState(statePath, st)
}

func orNone(s []string) string {
	if len(s) == 0 {
		return "(none)"
	}
	return strings.Join(s, " ")
}

func human(b int64) string {
	const unit = 1024
	if b < unit {
		return fmt.Sprintf("%d B", b)
	}
	div, exp := int64(unit), 0
	for n := b / unit; n >= unit; n /= unit {
		div *= unit
		exp++
	}
	return fmt.Sprintf("%.1f %ciB", float64(b)/float64(div), "KMGTPE"[exp])
}

func appCmd(args []string) error {
	list, err := apps.Load(appsPath)
	if err != nil {
		return err
	}
	installed, err := system.Installed()
	if err != nil {
		return err
	}
	has := func(a apps.App) bool {
		for _, p := range a.Packages {
			if !installed[p] {
				return false
			}
		}
		return true
	}
	if len(args) == 1 && args[0] == "list" {
		type row struct {
			apps.App
			Installed bool `json:"installed"`
		}
		rows := []row{}
		for _, a := range list {
			rows = append(rows, row{a, has(a)})
		}
		return emit(rows, func() {
			for _, r := range rows {
				mark := " "
				if r.Installed {
					mark = "*"
				}
				fmt.Printf("%s %-14s %-12s %s\n", mark, r.ID, r.Category, r.Description)
			}
		})
	}
	if len(args) != 2 || (args[0] != "install" && args[0] != "remove") {
		return flag.ErrHelp
	}
	a, ok := apps.Find(list, args[1])
	if !ok {
		return refused{fmt.Errorf("unknown app %q (see: kilnctl app list)", args[1])}
	}
	if args[0] == "install" {
		fmt.Printf("Install %s: %s\n", a.Name, strings.Join(a.Packages, " "))
	} else {
		for _, p := range a.Packages {
			if slices.Contains(modules.Protected, p) {
				return refused{fmt.Errorf("%s is a protected system package", p)}
			}
		}
		fmt.Printf("Remove %s: %s\n", a.Name, strings.Join(a.Packages, " "))
	}
	if dryRun {
		return nil
	}
	if err := preflight(); err != nil {
		return err
	}
	if err := confirm(); err != nil {
		return err
	}
	if args[0] == "install" {
		return system.Install(a.Packages)
	}
	return system.Remove(a.Packages)
}

func kernelCmd(args []string) error {
	running := kernels.Running(system.ReadInfo().Kernel)
	var installed []string
	for _, k := range kernels.Known {
		if system.Version(k) != "" {
			installed = append(installed, k)
		}
	}
	if len(args) == 1 && args[0] == "list" {
		type row struct {
			Name      string `json:"name"`
			Version   string `json:"version"`
			Installed bool   `json:"installed"`
			Running   bool   `json:"running"`
		}
		rows := []row{}
		repos := system.Repos()
		for _, k := range kernels.Known {
			v := system.Version(k)
			if v == "" && (!kernels.Offered(k, repos) || k == "linux-kiln" && !system.SupportsV3()) {
				continue // not installable from the configured repos
			}
			rows = append(rows, row{k, v, v != "", k == running})
		}
		return emit(rows, func() {
			for _, r := range rows {
				state := "available"
				if r.Running {
					state = "running"
				} else if r.Installed {
					state = "installed"
				}
				fmt.Printf("%-16s %-10s %s\n", r.Name, state, r.Version)
			}
		})
	}
	if len(args) != 2 || (args[0] != "install" && args[0] != "remove") {
		return flag.ErrHelp
	}
	k := args[1]
	if !kernels.IsKnown(k) {
		return refused{fmt.Errorf("unknown kernel %q; choose one of %s", k, strings.Join(kernels.Known, ", "))}
	}
	if args[0] == "install" && k == "linux-kiln" && !system.SupportsV3() {
		return refused{errors.New("linux-kiln requires x86-64-v3 CPU support")}
	}
	if args[0] == "install" && !kernels.Offered(k, system.Repos()) {
		return refused{fmt.Errorf("%s is not in any configured repository; the kiln repository is not available yet", k)}
	}
	if args[0] == "remove" {
		if !slices.Contains(installed, k) {
			return refused{fmt.Errorf("%s is not installed", k)}
		}
		if why := kernels.CanRemove(k, running, installed); why != "" {
			return refused{fmt.Errorf("cannot remove %s: %s", k, why)}
		}
	}
	fmt.Printf("%s %s, then regenerate the boot menu\n", map[string]string{"install": "Install", "remove": "Remove"}[args[0]], k)
	if dryRun {
		return nil
	}
	if err := preflight(); err != nil {
		return err
	}
	if err := confirm(); err != nil {
		return err
	}
	return system.ChangeKernel(k, args[0] == "install", slices.Contains(installed, k), "/boot/grub/grub.cfg")
}

// profileCmd drives power-profiles-daemon. Its polkit policy lets the active
// local user switch profiles, so this runs without pkexec.
func profileCmd(args []string) error {
	out, err := exec.Command("powerprofilesctl", "list").Output()
	if err != nil {
		return fmt.Errorf("power-profiles-daemon is not available (powerprofilesctl list: %w)", err)
	}
	ps := profiles.Parse(string(out))
	switch {
	case len(args) == 1 && args[0] == "list":
		return emit(ps, func() {
			for _, p := range ps {
				mark := " "
				if p.Active {
					mark = "*"
				}
				fmt.Printf("%s %-12s %s\n", mark, p.ID, p.Name)
			}
		})
	case len(args) == 2 && args[0] == "set":
		d := profiles.Daemon(args[1])
		ok := false
		for _, p := range ps {
			ok = ok || profiles.Daemon(p.ID) == d
		}
		if d == "" || !ok {
			var ids []string
			for _, p := range ps {
				ids = append(ids, p.ID)
			}
			return refused{fmt.Errorf("unknown or unsupported profile %q; this machine offers %s", args[1], strings.Join(ids, ", "))}
		}
		fmt.Printf("Switch to %s\n", args[1])
		if dryRun {
			return nil
		}
		if b, err := exec.Command("powerprofilesctl", "set", d).CombinedOutput(); err != nil {
			return fmt.Errorf("powerprofilesctl set %s: %w: %s", d, err, strings.TrimSpace(string(b)))
		}
		return nil
	}
	return flag.ErrHelp
}

func updateCmd(args []string) error {
	if len(args) != 1 {
		return flag.ErrHelp
	}
	switch args[0] {
	case "history":
		return history("/var/log/pacman.log")
	case "check":
		ups, err := system.CheckUpdates()
		if err != nil {
			return err
		}
		return emit(ups, func() {
			if len(ups) == 0 {
				fmt.Println("System is up to date.")
			}
			for _, u := range ups {
				fmt.Printf("%-32s %s -> %s\n", u.Name, u.From, u.To)
			}
		})
	case "apply":
		if dryRun {
			fmt.Println("Would run: pacman -Syu")
			return nil
		}
		if err := preflight(); err != nil {
			return err
		}
		if err := confirm(); err != nil {
			return err
		}
		if err := system.Upgrade(); err != nil {
			return err
		}
		if _, err := os.Stat("/run/archiso"); !os.IsNotExist(err) {
			return err
		}
		installed, err := system.Installed()
		if err != nil {
			return fmt.Errorf("upgrade completed but boot check failed: %w", err)
		}
		if issues := checkBoot("/boot", installed); len(issues) > 0 {
			return fmt.Errorf("upgrade completed; repair before reboot: %s", strings.Join(issues, ", "))
		}
		return nil
	}
	return flag.ErrHelp
}
