package kernels

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
	"time"
)

// fakeRoot has one healthy kernel, linux 7.1, running.
func fakeRoot(t *testing.T) string {
	t.Helper()
	root := t.TempDir()
	write(t, root, "usr/lib/modules/7.1/pkgbase", "linux\n")
	write(t, root, "usr/lib/modules/7.1/vmlinuz", "kernel 7.1")
	write(t, root, "boot/vmlinuz-linux", "kernel 7.1")
	write(t, root, "boot/initramfs-linux.img", "initramfs")
	age(t, root, "boot/vmlinuz-linux", time.Hour)
	return root
}

func write(t *testing.T, root, name, content string) {
	t.Helper()
	p := filepath.Join(root, name)
	if err := os.MkdirAll(filepath.Dir(p), 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(p, []byte(content), 0o644); err != nil {
		t.Fatal(err)
	}
}

func age(t *testing.T, root, name string, d time.Duration) {
	t.Helper()
	old := time.Now().Add(-d)
	if err := os.Chtimes(filepath.Join(root, name), old, old); err != nil {
		t.Fatal(err)
	}
}

func TestCheck(t *testing.T) {
	rm := func(name string) func(*testing.T, string) {
		return func(t *testing.T, root string) {
			if err := os.RemoveAll(filepath.Join(root, name)); err != nil {
				t.Fatal(err)
			}
		}
	}
	for _, c := range []struct {
		name    string
		running string
		change  func(*testing.T, string)
		reboot  bool
		problem string // "" = none expected
	}{
		{"healthy", "7.1", func(*testing.T, string) {}, false, ""},
		{"running kernel was replaced", "7.0", func(*testing.T, string) {}, true, ""},
		// DKMS leaves its modules behind when pacman removes the kernel's.
		{"leftover modules directory", "7.0", func(t *testing.T, r string) {
			write(t, r, "usr/lib/modules/7.0/updates/dkms/x.ko", "x")
		}, true, ""},
		{"kernel not copied to /boot", "7.1", rm("boot/vmlinuz-linux"), false, "vmlinuz-linux is missing"},
		{"old kernel in /boot", "7.1", func(t *testing.T, r string) {
			write(t, r, "boot/vmlinuz-linux", "kernel 7.0")
		}, false, "does not match"},
		{"no initramfs", "7.1", rm("boot/initramfs-linux.img"), false, "initramfs-linux.img is missing"},
		{"empty initramfs", "7.1", func(t *testing.T, r string) {
			write(t, r, "boot/initramfs-linux.img", "")
		}, false, "is empty"},
		{"stale initramfs", "7.1", func(t *testing.T, r string) {
			age(t, r, "boot/initramfs-linux.img", 2*time.Hour)
		}, false, "older than its kernel"},
		{"second kernel broken", "7.1", func(t *testing.T, r string) {
			write(t, r, "usr/lib/modules/6.6-lts/pkgbase", "linux-lts\n")
		}, false, "vmlinuz-linux-lts is missing"},
		{"no kernel at all", "7.1", rm("usr/lib/modules/7.1"), true, "no kernel"},
	} {
		t.Run(c.name, func(t *testing.T) {
			root := fakeRoot(t)
			c.change(t, root)
			h, err := Check(root, c.running)
			if err != nil {
				t.Fatal(err)
			}
			if h.RebootNeeded != c.reboot {
				t.Errorf("RebootNeeded = %v, want %v", h.RebootNeeded, c.reboot)
			}
			got := strings.Join(h.Problems, "; ")
			if (c.problem == "") != (got == "") || !strings.Contains(got, c.problem) {
				t.Errorf("Problems = %q, want %q", got, c.problem)
			}
		})
	}
}
