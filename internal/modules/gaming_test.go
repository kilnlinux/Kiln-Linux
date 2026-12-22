package modules

import (
	"slices"
	"testing"
)

// Enabling gaming on a clean system must bring the scheduler and its service.
func TestShippedGamingPlansScheduler(t *testing.T) {
	set, err := Load("../../modules")
	if err != nil {
		t.Fatal(err)
	}
	p, err := PlanEnable(set, State{}, "gaming", nil, false)
	if err != nil {
		t.Fatal(err)
	}
	for _, pkg := range []string{"scx-scheds", "ntsync-autoload"} {
		if !slices.Contains(p.Install, pkg) {
			t.Errorf("%s missing from %v", pkg, p.Install)
		}
	}
	if !slices.Contains(p.Services, "scx.service") {
		t.Errorf("scx.service missing from %v", p.Services)
	}
}
