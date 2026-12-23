package modules

import (
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"
)

func mod(id string, req []string, deps []string, conflicts []string, svcs []string) *Module {
	m := &Module{}
	m.Module.ID, m.Module.Name = id, id
	m.Packages.Required = req
	m.Dependencies.Modules = deps
	m.Conflicts.Modules = conflicts
	m.Services.Enable = svcs
	return m
}

func testSet() map[string]*Module {
	return map[string]*Module{
		"base-a":  mod("base-a", []string{"liba"}, nil, nil, []string{"a.service"}),
		"top":     mod("top", []string{"tool", "liba"}, []string{"base-a"}, nil, nil),
		"docker":  mod("docker", []string{"docker"}, nil, []string{"podman"}, nil),
		"podman":  mod("podman", []string{"podman"}, nil, nil, nil),
		"sharer":  mod("sharer", []string{"liba"}, nil, nil, []string{"a.service"}),
		"protect": mod("protect", []string{"sudo", "extra"}, nil, nil, nil),
	}
}

func TestEnableResolvesDepsFirstAndSkipsInstalled(t *testing.T) {
	p, err := PlanEnable(testSet(), State{}, "top", map[string]bool{"tool": true}, false)
	if err != nil {
		t.Fatal(err)
	}
	if !slices.Equal(p.Modules, []string{"base-a", "top"}) {
		t.Fatalf("order %v", p.Modules)
	}
	if !slices.Equal(p.Install, []string{"liba"}) || !slices.Equal(p.Present, []string{"tool"}) {
		t.Fatalf("install %v present %v", p.Install, p.Present)
	}
}

func TestEnableConflictsBothDirections(t *testing.T) {
	s := testSet()
	if _, err := PlanEnable(s, State{Enabled: map[string][]string{"podman": nil}}, "docker", nil, false); err == nil {
		t.Fatal("docker should conflict with enabled podman")
	}
	if _, err := PlanEnable(s, State{Enabled: map[string][]string{"docker": nil}}, "podman", nil, false); err == nil {
		t.Fatal("podman should conflict with enabled docker (one-sided declaration)")
	}
}

func TestEnableAlreadyEnabled(t *testing.T) {
	if _, err := PlanEnable(testSet(), State{Enabled: map[string][]string{"podman": nil}}, "podman", nil, false); err == nil {
		t.Fatal("want error")
	}
}

func TestDisableRefusesWhenDependedOn(t *testing.T) {
	st := State{Enabled: map[string][]string{"base-a": {"liba"}, "top": {"tool"}}}
	_, err := PlanDisable(testSet(), st, "base-a")
	if err == nil || !strings.Contains(err.Error(), "top") {
		t.Fatalf("got %v", err)
	}
}

func TestDisableOnlyRemovesOwnedUnneededUnprotected(t *testing.T) {
	st := State{Enabled: map[string][]string{
		"base-a":  {"liba"},
		"sharer":  nil, // liba was already present when sharer was enabled
		"protect": {"sudo", "extra"},
	}}
	p, err := PlanDisable(testSet(), st, "base-a")
	if err != nil {
		t.Fatal(err)
	}
	if len(p.Remove) != 0 || !slices.Equal(p.Keep, []string{"liba"}) || len(p.Services) != 0 {
		t.Fatalf("liba and a.service are needed by sharer: %+v", p)
	}
	p, err = PlanDisable(testSet(), st, "protect")
	if err != nil {
		t.Fatal(err)
	}
	if !slices.Equal(p.Remove, []string{"extra"}) || !slices.Equal(p.Keep, []string{"sudo"}) {
		t.Fatalf("%+v", p)
	}
}

func TestLoadRejectsCycleAndUnknownKeys(t *testing.T) {
	dir := t.TempDir()
	write := func(name, body string) {
		if err := os.WriteFile(filepath.Join(dir, name), []byte(body), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	write("a.toml", "[Module]\nid=\"a\"\nname=\"A\"\n[Dependencies]\nmodules=[\"b\"]\n")
	write("b.toml", "[Module]\nid=\"b\"\nname=\"B\"\n[Dependencies]\nmodules=[\"a\"]\n")
	if _, err := Load(dir); err == nil || !strings.Contains(err.Error(), "cycle") {
		t.Fatalf("got %v", err)
	}
	write("b.toml", "[Module]\nid=\"b\"\nname=\"B\"\ntypo=1\n")
	if _, err := Load(dir); err == nil || !strings.Contains(err.Error(), "unknown keys") {
		t.Fatalf("got %v", err)
	}
}

// The shipped definitions must always load.
func TestShippedModulesLoad(t *testing.T) {
	set, err := Load("../../modules")
	if err != nil {
		t.Fatal(err)
	}
	if len(set) < 5 {
		t.Fatalf("only %d modules", len(set))
	}
}

func TestPendingAndStaleDefinitions(t *testing.T) {
	st := State{Enabled: map[string][]string{"gone": nil, "base-a": {"liba"}}, Pending: map[string]bool{"base-a": true}}
	p, err := PlanEnable(testSet(), st, "base-a", map[string]bool{"liba": true}, false)
	if err != nil || len(p.Install) != 0 || len(p.Services) != 1 {
		t.Fatalf("%+v %v", p, err)
	}
	d, err := PlanDisable(testSet(), st, "base-a")
	if err != nil || len(d.Services)+len(d.Disable) != 0 {
		t.Fatalf("unowned services: %+v %v", d, err)
	}
}

func TestSharedOwnershipUntilLastDisable(t *testing.T) {
	st := State{Enabled: map[string][]string{"base-a": {"liba"}, "sharer": nil}, Started: map[string]bool{"a.service": true}}
	d, err := PlanDisable(testSet(), st, "base-a")
	if err != nil || len(d.Services)+len(d.Remove) != 0 {
		t.Fatalf("%+v %v", d, err)
	}
	d.Commit(st)
	d, err = PlanDisable(testSet(), st, "sharer")
	if err != nil || !slices.Equal(d.Remove, []string{"liba"}) || !slices.Equal(d.Services, []string{"a.service"}) || len(d.Disable) != 0 {
		t.Fatalf("%+v %v", d, err)
	}
}
