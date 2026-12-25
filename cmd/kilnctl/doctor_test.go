package main

import (
	"os"
	"path/filepath"
	"testing"
)

func TestCheckBoot(t *testing.T) {
	dir := t.TempDir()
	installed := map[string]bool{"linux": true, "linux-lts": true}
	for _, file := range []string{"vmlinuz-linux", "initramfs-linux.img", "vmlinuz-linux-lts", "initramfs-linux-lts.img"} {
		if err := os.WriteFile(filepath.Join(dir, file), []byte("image"), 0600); err != nil {
			t.Fatal(err)
		}
	}
	if issues := checkBoot(dir, installed); len(issues) != 0 {
		t.Fatal(issues)
	}
	if err := os.Truncate(filepath.Join(dir, "initramfs-linux-lts.img"), 0); err != nil {
		t.Fatal(err)
	}
	if err := os.Remove(filepath.Join(dir, "vmlinuz-linux")); err != nil {
		t.Fatal(err)
	}
	if issues := checkBoot(dir, installed); len(issues) != 2 {
		t.Fatal(issues)
	}
	if len(checkBoot(dir, nil)) == 0 {
		t.Fatal("missing kernel undetected")
	}
}
