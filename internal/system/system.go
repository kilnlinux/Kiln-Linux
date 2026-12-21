// Package system wraps the host tools kilnctl drives (pacman, systemctl) and
// reads system facts from /proc. Nothing here builds shell strings: every call
// is an argv, so package names cannot inject commands.
package system

import (
	"bufio"
	"bytes"
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"
	"syscall"
	"time"
)

// Installed returns the names of all installed packages.
func Installed() (map[string]bool, error) {
	out, err := exec.Command("pacman", "-Qq").Output()
	if err != nil {
		return nil, fmt.Errorf("pacman -Qq: %w", err)
	}
	set := map[string]bool{}
	for _, l := range strings.Fields(string(out)) {
		set[l] = true
	}
	return set, nil
}

// InstalledSize sums "Installed Size" from the sync databases for pkgs.
// Dependencies pulled in by pacman are not counted, so this is a lower bound.
func InstalledSize(pkgs []string) (int64, error) {
	if len(pkgs) == 0 {
		return 0, nil
	}
	cmd := exec.Command("pacman", append([]string{"-Si", "--"}, pkgs...)...)
	cmd.Env = append(os.Environ(), "LC_ALL=C")
	var stderr bytes.Buffer
	cmd.Stderr = &stderr
	out, err := cmd.Output()
	if err != nil {
		return 0, fmt.Errorf("pacman -Si: %s", strings.TrimSpace(stderr.String()))
	}
	var total float64
	sc := bufio.NewScanner(bytes.NewReader(out))
	for sc.Scan() {
		k, v, ok := strings.Cut(sc.Text(), ":")
		if !ok || strings.TrimSpace(k) != "Installed Size" {
			continue
		}
		f := strings.Fields(v) // e.g. "12.34 MiB"
		if len(f) != 2 {
			continue
		}
		n, _ := strconv.ParseFloat(f[0], 64)
		mult := map[string]float64{"B": 1, "KiB": 1 << 10, "MiB": 1 << 20, "GiB": 1 << 30}[f[1]]
		total += n * mult
	}
	return int64(total), nil
}

// run shows a tool's progress on stderr, never stdout: kilnctl's stdout carries
// only its own output, so --json stays parseable on real (non-dry-run) runs.
func run(name string, args ...string) error {
	cmd := exec.Command(name, args...)
	cmd.Stdin, cmd.Stdout, cmd.Stderr = os.Stdin, os.Stderr, os.Stderr
	if err := cmd.Run(); err != nil {
		return fmt.Errorf("%s %s: %w", name, strings.Join(args, " "), err)
	}
	return nil
}

// RequiredBy returns, for each installed package in pkgs, the installed
// packages that depend on it (pacman -Qi "Required By").
func RequiredBy(pkgs []string) (map[string][]string, error) {
	if len(pkgs) == 0 {
		return map[string][]string{}, nil
	}
	cmd := exec.Command("pacman", append([]string{"-Qi", "--"}, pkgs...)...)
	cmd.Env = append(os.Environ(), "LC_ALL=C")
	var stderr bytes.Buffer
	cmd.Stderr = &stderr
	out, err := cmd.Output()
	if err != nil {
		return nil, fmt.Errorf("pacman -Qi: %s", strings.TrimSpace(stderr.String()))
	}
	return parseRequiredBy(string(out)), nil
}

func parseRequiredBy(qi string) map[string][]string {
	m := map[string][]string{}
	var name string
	for _, l := range strings.Split(qi, "\n") {
		k, v, ok := strings.Cut(l, ":")
		if !ok {
			continue
		}
		switch strings.TrimSpace(k) {
		case "Name":
			name = strings.TrimSpace(v)
		case "Required By":
			if f := strings.Fields(v); len(f) > 0 && f[0] != "None" {
				m[name] = f
			}
		}
	}
	return m
}

// PacmanLocked reports whether another pacman transaction holds the db lock.
func PacmanLocked() bool {
	_, err := os.Stat("/var/lib/pacman/db.lck")
	return err == nil
}

func Install(pkgs []string) error {
	if len(pkgs) == 0 {
		return nil
	}
	// -Syu, never -Sy: a partial upgrade is unsupported on Arch.
	return run("pacman", append([]string{"-Syu", "--needed", "--noconfirm", "--"}, pkgs...)...)
}

func Remove(pkgs []string) error {
	if len(pkgs) == 0 {
		return nil
	}
	// -Rs drops now-unneeded deps; pacman itself refuses if another package requires one.
	return run("pacman", append([]string{"-Rs", "--noconfirm", "--"}, pkgs...)...)
}

func EnableServices(units []string) error {
	if len(units) == 0 {
		return nil
	}
	return run("systemctl", append([]string{"enable", "--now", "--"}, units...)...)
}

func DisableServices(units []string) error {
	if len(units) == 0 {
		return nil
	}
	return run("systemctl", append([]string{"disable", "--now", "--"}, units...)...)
}

// LoadState reads a JSON file into v; a missing file leaves v unchanged.
func LoadState(path string, v any) error {
	b, err := os.ReadFile(path)
	if errors.Is(err, os.ErrNotExist) {
		return nil
	}
	if err != nil {
		return err
	}
	return json.Unmarshal(b, v)
}

// SaveState writes atomically so a crash never leaves a half-written file.
func SaveState(path string, v any) error {
	if err := os.MkdirAll(filepath.Dir(path), 0o755); err != nil {
		return err
	}
	b, err := json.MarshalIndent(v, "", "  ")
	if err != nil {
		return err
	}
	tmp := path + ".tmp"
	if err := os.WriteFile(tmp, append(b, '\n'), 0o644); err != nil {
		return err
	}
	return os.Rename(tmp, path)
}

type Info struct {
	OS       string `json:"os"`
	Kernel   string `json:"kernel"`
	CPU      string `json:"cpu"`
	MemTotal int64  `json:"mem_total_bytes"`
	MemAvail int64  `json:"mem_available_bytes"`
	Uptime   string `json:"uptime"`
}

func ReadInfo() Info {
	var i Info
	i.OS = osRelease("PRETTY_NAME")
	if b, err := os.ReadFile("/proc/sys/kernel/osrelease"); err == nil {
		i.Kernel = strings.TrimSpace(string(b))
	}
	i.CPU = procField("/proc/cpuinfo", "model name")
	i.MemTotal = kib(procField("/proc/meminfo", "MemTotal"))
	i.MemAvail = kib(procField("/proc/meminfo", "MemAvailable"))
	if b, err := os.ReadFile("/proc/uptime"); err == nil {
		if f := strings.Fields(string(b)); len(f) > 0 {
			s, _ := strconv.ParseFloat(f[0], 64)
			i.Uptime = (time.Duration(s) * time.Second).String()
		}
	}
	return i
}

func osRelease(key string) string {
	for _, p := range []string{"/etc/os-release", "/usr/lib/os-release"} {
		b, err := os.ReadFile(p)
		if err != nil {
			continue
		}
		for _, l := range strings.Split(string(b), "\n") {
			if v, ok := strings.CutPrefix(l, key+"="); ok {
				return strings.Trim(v, `"`)
			}
		}
	}
	return ""
}

func procField(path, key string) string {
	b, err := os.ReadFile(path)
	if err != nil {
		return ""
	}
	for _, l := range strings.Split(string(b), "\n") {
		k, v, ok := strings.Cut(l, ":")
		if ok && strings.TrimSpace(k) == key {
			return strings.TrimSpace(v)
		}
	}
	return ""
}

func kib(s string) int64 {
	n, _ := strconv.ParseInt(strings.TrimSuffix(s, " kB"), 10, 64)
	return n * 1024
}

// Update is one pending package upgrade.
type Update struct {
	Name string `json:"name"`
	From string `json:"from"`
	To   string `json:"to"`
}

// CheckUpdates uses checkupdates (pacman-contrib): it syncs a temporary copy of
// the databases, so it needs no root and never causes a partial upgrade.
func CheckUpdates() ([]Update, error) {
	cmd := exec.Command("checkupdates")
	cmd.Env = append(os.Environ(), "LC_ALL=C")
	var stderr bytes.Buffer
	cmd.Stderr = &stderr
	out, err := cmd.Output()
	var ee *exec.ExitError
	if errors.As(err, &ee) && ee.ExitCode() == 2 {
		return []Update{}, nil // 2 = no updates
	}
	if err != nil {
		return nil, fmt.Errorf("checkupdates: %v %s", err, strings.TrimSpace(stderr.String()))
	}
	ups := []Update{}
	for _, l := range strings.Split(strings.TrimSpace(string(out)), "\n") {
		f := strings.Fields(l) // "name old -> new"
		if len(f) == 4 && f[2] == "->" {
			ups = append(ups, Update{f[0], f[1], f[3]})
		}
	}
	return ups, nil
}

// Upgrade runs a full system upgrade, the only supported way on Arch.
func Upgrade() error { return run("pacman", "-Syu", "--noconfirm") }

// SnapshotsOn reports whether snap-pac snapshots the root filesystem around
// every pacman transaction (set up by the installer on Btrfs).
func SnapshotsOn() bool {
	for _, p := range []string{"/etc/snapper/configs/root", "/usr/share/libalpm/hooks/05-snap-pac-pre.hook"} {
		if _, err := os.Stat(p); err != nil {
			return false
		}
	}
	return true
}

// InSnapshot reports whether the system was booted from a snapshot in the boot
// menu: its root is an overlay in RAM, like the live medium's.
func InSnapshot() bool {
	const overlay = 0x794c7630 // OVERLAYFS_SUPER_MAGIC, statfs(2)
	var st syscall.Statfs_t
	if err := syscall.Statfs("/", &st); err != nil || st.Type != overlay {
		return false
	}
	_, err := os.Stat("/run/archiso")
	return err != nil
}

// Version returns the installed version of pkg, or "" if not installed.
func Version(pkg string) string {
	out, err := exec.Command("pacman", "-Q", "--", pkg).Output()
	if err != nil {
		return ""
	}
	if f := strings.Fields(string(out)); len(f) == 2 {
		return f[1]
	}
	return ""
}

// Repos lists the repositories in pacman.conf (pacman-conf needs no root or network).
func Repos() []string {
	out, err := exec.Command("pacman-conf", "--repo-list").Output()
	if err != nil {
		return nil
	}
	return strings.Fields(string(out))
}

// RegenerateGrub rewrites the GRUB menu after kernels change; a no-op on
// systems without GRUB.
func RegenerateGrub() error {
	if _, err := os.Stat("/boot/grub/grub.cfg"); err != nil {
		return nil
	}
	return run("grub-mkconfig", "-o", "/boot/grub/grub.cfg")
}
