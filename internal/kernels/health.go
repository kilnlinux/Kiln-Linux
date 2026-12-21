package kernels

import (
	"bytes"
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strings"
)

// Health says whether the installed kernels will boot and whether the running
// one is still installed.
type Health struct {
	RebootNeeded bool     `json:"reboot_needed"`
	Problems     []string `json:"problems"`
}

// Check compares /usr/lib/modules with /boot under root ("/" outside tests).
// pacman reports success even when the hook that writes the kernel and
// initramfs to /boot fails; this catches that before the user restarts.
func Check(root, running string) (Health, error) {
	h := Health{Problems: []string{}}
	modules := filepath.Join(root, "usr/lib/modules")
	// Every Arch kernel package puts its name in <version>/pkgbase.
	bases, err := filepath.Glob(filepath.Join(modules, "*/pkgbase"))
	if err != nil {
		return h, err
	}
	// pacman deletes the old modules on an upgrade; without them the running
	// kernel cannot load anything new (USB devices, filesystems, VPNs).
	if _, err := os.Stat(filepath.Join(modules, running, "pkgbase")); err != nil {
		h.RebootNeeded = true
	}
	dirs := map[string][]string{}
	for _, f := range bases {
		b, err := os.ReadFile(f)
		if err != nil {
			return h, err
		}
		name := strings.TrimSpace(string(b))
		dirs[name] = append(dirs[name], filepath.Dir(f))
	}
	if len(dirs) == 0 {
		h.Problems = append(h.Problems, "no kernel is installed")
	}
	names := make([]string, 0, len(dirs))
	for n := range dirs {
		names = append(names, n)
	}
	sort.Strings(names)
	for _, n := range names {
		p, err := checkKernel(root, n, dirs[n])
		if err != nil {
			return h, err
		}
		if p != "" {
			h.Problems = append(h.Problems, p)
		}
	}
	return h, nil
}

func checkKernel(root, name string, dirs []string) (string, error) {
	image := "/boot/vmlinuz-" + name
	initramfs := "/boot/initramfs-" + name + ".img"
	boot, err := os.ReadFile(filepath.Join(root, image))
	if os.IsNotExist(err) {
		return image + " is missing", nil
	} else if err != nil {
		return "", err
	}
	match := false
	for _, d := range dirs {
		b, err := os.ReadFile(filepath.Join(d, "vmlinuz"))
		if err != nil && !os.IsNotExist(err) {
			return "", err
		}
		match = match || (err == nil && bytes.Equal(b, boot))
	}
	if !match {
		return fmt.Sprintf("%s does not match the installed modules (%s)", image, filepath.Base(dirs[len(dirs)-1])), nil
	}
	k, err := os.Stat(filepath.Join(root, image))
	if err != nil {
		return "", err
	}
	i, err := os.Stat(filepath.Join(root, initramfs))
	switch {
	case os.IsNotExist(err):
		return initramfs + " is missing", nil
	case err != nil:
		return "", err
	case i.Size() == 0:
		return initramfs + " is empty", nil
	case i.ModTime().Before(k.ModTime()):
		return initramfs + " is older than its kernel", nil
	}
	return "", nil
}
