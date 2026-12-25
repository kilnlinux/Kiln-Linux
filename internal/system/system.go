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
	"slices"
	"strconv"
	"strings"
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

// ResolveInstall uses the local sync databases without refreshing or changing them.
// The actual full upgrade may also download unrelated updates.
func ResolveInstall(pkgs []string) ([]string, int64, error) {
	if len(pkgs) == 0 {
		return nil, 0, nil
	}
	cmd := exec.Command("pacman", append([]string{"-Sp", "--needed", "--noconfirm", "--print-format", "%n %s", "--"}, pkgs...)...)
	var stderr bytes.Buffer
	cmd.Stderr = &stderr
	out, err := cmd.Output()
	if err != nil {
		return nil, 0, fmt.Errorf("pacman -Sp: %w: %s", err, strings.TrimSpace(stderr.String()))
	}
	var names []string
	var total int64
	for line := range strings.SplitSeq(strings.TrimSpace(string(out)), "\n") {
		name, size, _ := strings.Cut(line, " ")
		n, err := strconv.ParseInt(size, 10, 64)
		if err != nil || n < 0 || name == "" {
			return nil, 0, fmt.Errorf("unexpected pacman package size: %q", line)
		}
		names = append(names, name)
		total += n
	}
	return names, total, nil
}

// InstalledSize sums "Installed Size" from the sync databases for pkgs.
// Dependencies are included when pkgs comes from ResolveInstall.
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

func run(name string, args ...string) error {
	cmd := exec.Command(name, args...)
	cmd.Stdin, cmd.Stdout, cmd.Stderr = os.Stdin, os.Stdout, os.Stderr
	if err := cmd.Run(); err != nil {
		return fmt.Errorf("%s %s: %w", name, strings.Join(args, " "), err)
	}
	return nil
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
	// Avoid recursive removal: -Rs drops now-unneeded deps; pacman itself refuses if another package requires one.
	return run("pacman", append([]string{"-R", "--noconfirm", "--"}, pkgs...)...)
}

// ServiceChanges returns only the transitions still needed by the caller.
func ServiceChanges(units []string, activating bool) (enable, start []string, err error) {
	for _, unit := range units {
		out, err := exec.Command("systemctl", "show", "-p", "UnitFileState", "-p", "ActiveState", "--", unit).Output()
		if err != nil {
			return nil, nil, fmt.Errorf("inspect %s: %w", unit, err)
		}
		fields := strings.Fields(string(out))
		if slices.Contains(fields, "UnitFileState=disabled") && activating ||
			slices.Contains(fields, "UnitFileState=enabled") && !activating {
			enable = append(enable, unit)
		}
		if slices.Contains(fields, "ActiveState=active") != activating {
			start = append(start, unit)
		}
	}
	return enable, start, nil
}

func Services(action string, units []string) error {
	if len(units) == 0 {
		return nil
	}
	return run("systemctl", append([]string{action, "--"}, units...)...)
}

func RemoveModule(pkgs, disable, stop []string) error {
	enabled, _, err := ServiceChanges(disable, false)
	if err != nil {
		return err
	}
	_, active, err := ServiceChanges(stop, false)
	if err != nil {
		return err
	}
	if err = Services("disable", enabled); err == nil {
		if err = Services("stop", active); err == nil {
			err = Remove(pkgs)
		}
	}
	if err != nil {
		return errors.Join(err, Services("enable", enabled), Services("start", active))
	}
	return nil
}

func SupportsV3() bool {
	cmd := exec.Command("/usr/lib/ld-linux-x86-64.so.2", "--help")
	cmd.Env = append(os.Environ(), "LC_ALL=C")
	out, err := cmd.Output()
	return err == nil && bytes.Contains(out, []byte("x86-64-v3 (supported"))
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

// ChangeKernel calls RegenerateGrub to rewrite the GRUB menu after kernels change; a no-op on
// systems without GRUB.
func RegenerateGrub(path, name string, install bool) error {
	dir, err := os.MkdirTemp(filepath.Dir(path), ".kiln-grub-")
	if err != nil {
		return err
	}
	defer os.RemoveAll(dir)
	tmp := filepath.Join(dir, "grub.cfg")
	if err := run("grub-mkconfig", "-o", tmp); err != nil {
		return err
	}
	data, err := os.ReadFile(tmp)
	if err != nil {
		return err
	}
	var linux, found bool
	for line := range strings.SplitSeq(string(data), "\n") {
		fields := strings.Fields(line)
		if len(fields) < 2 || (fields[0] != "linux" && fields[0] != "linuxefi") {
			continue
		}
		image := filepath.Base(fields[1])
		linux = linux || strings.HasPrefix(image, "vmlinuz-")
		found = found || image == "vmlinuz-"+name
	}
	if !linux || found != install {
		return fmt.Errorf("generated GRUB menu does not reflect the kernel change for %s", name)
	}
	if err := run("grub-script-check", tmp); err != nil {
		return err
	}
	return os.Rename(tmp, path)
}

func ChangeKernel(name string, install, installed bool, menu string) error {
	_, err := os.Stat(menu)
	grub := err == nil
	if !grub && !errors.Is(err, os.ErrNotExist) {
		return err
	}
	if grub {
		for _, tool := range []string{"grub-mkconfig", "grub-script-check"} {
			if _, err := exec.LookPath(tool); err != nil {
				return err
			}
		}
	}
	var version string
	if grub && !install {
		version = Version(name)
		if version == "" {
			return fmt.Errorf("cannot determine rollback version for %s", name)
		}
	}
	pkgs := []string{name}
	if install {
		err = Install(pkgs)
	} else {
		err = Remove(pkgs)
	}
	if err != nil || !grub {
		return err
	}
	if err = RegenerateGrub(menu, name, install); err == nil {
		return nil
	}
	if !install {
		// Restore only the removed version, without upgrading unrelated packages.
		archive := "/var/cache/pacman/pkg/" + name + "-" + version + "-x86_64.pkg.tar.zst"
		var restore error
		if _, statErr := os.Stat(archive); statErr == nil {
			restore = run("pacman", "-U", "--noconfirm", "--", archive)
		} else {
			restore = run("pacman", "-S", "--needed", "--noconfirm", "--", name+"="+version)
		}
		if restore != nil {
			return fmt.Errorf("GRUB update failed: %w; restoring %s failed: %w; repair before reboot", err, name, restore)
		}
		return fmt.Errorf("GRUB update failed: %w; reinstalled %s and retained previous menu", err, name)
	}
	if !installed {
		if undo := Remove(pkgs); undo != nil {
			return fmt.Errorf("GRUB update failed: %w; undoing install failed: %w", err, undo)
		}
		return fmt.Errorf("GRUB update failed: %w; removed newly installed %s", err, name)
	}
	return fmt.Errorf("GRUB update failed: %w; retained previous menu", err)
}
