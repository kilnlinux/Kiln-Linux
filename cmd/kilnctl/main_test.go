package main

import (
	"kiln/internal/modules"
	"kiln/internal/system"
	"os"
	"path/filepath"
	"testing"
)

func TestRetryActivation(t *testing.T) {
	dir := t.TempDir()
	t.Setenv("PATH", dir)
	old := statePath
	defer func() { statePath = old }()
	statePath = filepath.Join(dir, "state")
	script := `#!/bin/sh
case "$1" in
  show) echo UnitFileState=disabled; echo ActiveState=inactive ;;
  start) [ "$RETRY" = yes ] ;;
esac
`
	t.Setenv("RETRY", "no")
	if err := os.WriteFile(filepath.Join(dir, "systemctl"), []byte(script), 0755); err != nil {
		t.Fatal(err)
	}
	set, err := modules.Load("../../modules")
	if err != nil {
		t.Fatal(err)
	}
	st := modules.State{Enabled: map[string][]string{"bluetooth": {"bluez"}}, Pending: map[string]bool{"bluetooth": true}}
	set["bluetooth"].Validation.Paths = nil
	for _, retry := range []bool{false, true} {
		if retry {
			t.Setenv("RETRY", "yes")
		}
		plan, err := modules.PlanEnable(set, st, "bluetooth", map[string]bool{"bluez": true, "bluez-utils": true}, false)
		if err != nil {
			t.Fatal(err)
		}
		if err = activateModules(set, st, plan); (err == nil) != retry {
			t.Fatalf("retry=%v: %v", retry, err)
		}
		st = modules.State{}
		if err = system.LoadState(statePath, &st); err != nil {
			t.Fatal(err)
		}
		if st.Pending["bluetooth"] == retry || !st.Started["bluetooth.service"] || len(st.Enabled["bluetooth"]) != 1 {
			t.Fatalf("%+v", st)
		}
	}
}

func TestUnsupportedKilnCPU(t *testing.T) {
	t.Setenv("GLIBC_TUNABLES", "glibc.cpu.hwcaps=-AVX2")
	t.Setenv("PATH", t.TempDir())
	if err := kernelCmd([]string{"install", "linux-kiln"}); err == nil || err.Error() != "linux-kiln requires x86-64-v3 CPU support" {
		t.Fatalf("got %v", err)
	}
}
