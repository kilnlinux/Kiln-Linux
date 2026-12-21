package main

import (
	"os"
	"path/filepath"
	"testing"
)

func TestReadPerf(t *testing.T) {
	root := t.TempDir()
	if got := readPerf(root); got != (perfStatus{}) {
		t.Fatalf("no zram, no sched_ext: %+v", got)
	}
	for name, body := range map[string]string{
		// A disk swap file must not count as zram.
		"proc/swaps": "Filename\t\t\t\tType\t\tSize\t\tUsed\t\tPriority\n" +
			"/dev/zram0                              partition\t2097148\t\t512\t\t100\n" +
			"/swap/swapfile                          file\t\t8388604\t\t0\t\t-2\n",
		"sys/kernel/sched_ext/root/ops": "lavd_1.1.5_x86_64_unknown_linux_gnu\n",
	} {
		p := filepath.Join(root, name)
		if err := os.MkdirAll(filepath.Dir(p), 0o755); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(p, []byte(body), 0o644); err != nil {
			t.Fatal(err)
		}
	}
	if got, want := readPerf(root), (perfStatus{ZramBytes: 2097148 * 1024, Scheduler: "scx_lavd"}); got != want {
		t.Fatalf("got %+v want %+v", got, want)
	}
}

func TestSchedName(t *testing.T) {
	for ops, want := range map[string]string{
		"":                                 "",
		"simple":                           "scx_simple",
		"scx_rusty_1.0.0_x86_64":           "scx_rusty",
		"bpfland_1.1.5_x86_64-linux-gnu":   "scx_bpfland",
		"two_words_1.2.3_g1234abcd_x86_64": "scx_two_words",
	} {
		if got := schedName(ops); got != want {
			t.Errorf("schedName(%q) = %q, want %q", ops, got, want)
		}
	}
}
