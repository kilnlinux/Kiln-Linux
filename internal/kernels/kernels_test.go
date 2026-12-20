package kernels

import "testing"

func TestRunning(t *testing.T) {
	for rel, want := range map[string]string{
		"6.12.4-arch1-1":              "linux",
		"7.3.10-arch1-1-kiln":         "linux-kiln",
		"6.6.60-1-lts":                "linux-lts",
		"6.12.4-zen1-1-zen":           "linux-zen",
		"6.12.4-hardened1-1-hardened": "linux-hardened",
		"7.3.9-1-cachyos-eac":         "",
	} {
		if got := Running(rel); got != want {
			t.Errorf("Running(%q) = %q, want %q", rel, got, want)
		}
	}
}

func TestCanRemove(t *testing.T) {
	if CanRemove("linux", "linux", []string{"linux", "linux-lts"}) == "" {
		t.Error("removed running kernel")
	}
	if CanRemove("linux-lts", "linux", []string{"linux-lts"}) == "" {
		t.Error("removed last kernel")
	}
	if CanRemove("linux-lts", "linux", []string{"linux", "linux-lts"}) != "" {
		t.Error("refused a safe removal")
	}
}

func TestOffered(t *testing.T) {
	core := []string{"core", "extra"}
	if Offered("linux-kiln", core) {
		t.Error("linux-kiln offered without the kiln repo")
	}
	if !Offered("linux-kiln", append(core, "kiln")) || !Offered("linux-lts", core) {
		t.Error("kernel with its repo not offered")
	}
}
