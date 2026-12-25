package system

import (
	"os"
	"path/filepath"
	"testing"
)

func fakeTools(t *testing.T, tools map[string]string) string {
	dir := t.TempDir()
	t.Setenv("PATH", dir)
	t.Setenv("LOG", filepath.Join(dir, "log"))
	for name, body := range tools {
		if err := os.WriteFile(filepath.Join(dir, name), []byte("#!/bin/sh\n"+body+"\n"), 0755); err != nil {
			t.Fatal(err)
		}
	}
	return dir
}

func TestRemovalFailureRestoresServices(t *testing.T) {
	fakeTools(t, map[string]string{
		"systemctl": `if [ "$1" = show ]; then
            echo ActiveState=active
            echo UnitFileState=enabled
        else echo "$*" >> "$LOG"; fi`,
		"pacman": `echo "$*" >> "$LOG"; exit 1`,
	})
	units := []string{"cups.socket"}
	enable, start, err := ServiceChanges(units, true)
	if err != nil || len(enable)+len(start) != 0 {
		t.Fatalf("%v %v %v", enable, start, err)
	}
	if RemoveModule([]string{"cups"}, units, units) == nil {
		t.Fatal("missing removal error")
	}
	b, err := os.ReadFile(os.Getenv("LOG"))
	if err != nil || string(b) != `disable -- cups.socket
stop -- cups.socket
-R --noconfirm -- cups
enable -- cups.socket
start -- cups.socket
` {
		t.Fatalf("%s %v", b, err)
	}
}

func TestKernelRollback(t *testing.T) {
	dir := fakeTools(t, map[string]string{
		"pacman":            `if [ "$1" = -Q ]; then echo linux-lts 1.test-1; else echo "$*" >> "$LOG"; fi`,
		"grub-mkconfig":     `echo linux /boot/vmlinuz-linux > "$2"`,
		"grub-script-check": `exit 1`,
	})
	menu := filepath.Join(dir, "grub.cfg")
	if err := os.WriteFile(menu, []byte("old"), 0600); err != nil {
		t.Fatal(err)
	}
	if ChangeKernel("linux-lts", false, true, menu) == nil {
		t.Fatal("accepted broken menu")
	}
	b, err := os.ReadFile(menu)
	if err != nil || string(b) != "old" {
		t.Fatal("lost previous menu")
	}
	b, err = os.ReadFile(os.Getenv("LOG"))
	if err != nil || string(b) != `-R --noconfirm -- linux-lts
-S --needed --noconfirm -- linux-lts=1.test-1
` {
		t.Fatalf("%s %v", b, err)
	}
}

func TestGrubChecksKernelEntries(t *testing.T) {
	dir := fakeTools(t, map[string]string{
		"grub-mkconfig":     `echo linux /boot/vmlinuz-linux-lts > "$2"`,
		"grub-script-check": `exit 0`,
	})
	menu := filepath.Join(dir, "grub.cfg")
	if RegenerateGrub(menu, "linux", true) == nil {
		t.Fatal("linux-lts counted as linux")
	}
	if err := RegenerateGrub(menu, "linux-lts", true); err != nil {
		t.Fatal(err)
	}
}

func TestResolveInstall(t *testing.T) {
	fakeTools(t, map[string]string{"pacman": `case "$1" in
 -Sp) printf 'dep 15\napp 50\n' ;;
 -Si) [ "$*" = "-Si -- dep app" ] || exit 1
     printf 'Installed Size : 1.0 KiB\nInstalled Size : 2.0 KiB\n' ;;
 *) exit 1 ;;
 esac`})
	names, download, err := ResolveInstall([]string{"app"})
	if err != nil || download != 65 {
		t.Fatal(download, err)
	}
	if installed, err := InstalledSize(names); err != nil || installed != 3072 {
		t.Fatal(installed, err)
	}
}
