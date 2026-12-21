package main

import (
	"encoding/json"
	"strings"
	"testing"

	"kiln/internal/system"
)

func TestUpdateReport(t *testing.T) {
	ups := []system.Update{{Name: "bash", From: "5.2-1", To: "5.3-1"}, {Name: "linux", From: "7.0-1", To: "7.1-1"}, {Name: "linux-firmware", From: "1", To: "2"}}
	r := newUpdateReport(ups, true, true)
	if len(r.Kernels) != 1 || r.Kernels[0] != "linux" {
		t.Errorf("Kernels = %v, want [linux]", r.Kernels)
	}
	var b strings.Builder
	r.printPlan(&b)
	for _, want := range []string{"5.2-1 -> 5.3-1", "Packages:  3", "Kernel:    linux;", "before and after"} {
		if !strings.Contains(b.String(), want) {
			t.Errorf("plan lacks %q:\n%s", want, b.String())
		}
	}
}

func TestUpdateReportNothingToDo(t *testing.T) {
	r := newUpdateReport([]system.Update{}, false, true)
	var b strings.Builder
	r.printPlan(&b)
	if b.String() != "System is up to date.\n" {
		t.Errorf("plan = %q", b.String())
	}
	// Lists stay lists for readers of the JSON, and "after" only follows a real run.
	j, err := json.Marshal(r)
	if err != nil || string(j) != `{"updates":[],"kernels":[],"snapshot":false,"dry_run":true}` {
		t.Errorf("json = %s, %v", j, err)
	}
}
