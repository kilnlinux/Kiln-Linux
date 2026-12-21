package main

import (
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestEditMultilib(t *testing.T) {
	read := func(p string) string {
		b, err := os.ReadFile(p)
		if err != nil {
			t.Fatal(err)
		}
		return string(b)
	}
	yes, no := read("testdata/enabled.conf"), read("testdata/disabled.conf")
	for _, tc := range []struct {
		name, in, want string
		on, current    bool
	}{
		{"enable", no, yes, true, false}, {"disable", yes, no, false, true}, {"enabled", yes, yes, true, true}, {"disabled", no, no, false, false},
		{"CRLF", "  # [multilib]\r\n\t#Include= /etc/pacman.d/mirrorlist\r\n", "   [multilib]\r\n\tInclude= /etc/pacman.d/mirrorlist\r\n", true, false},
	} {
		t.Run(tc.name, func(t *testing.T) {
			got, current, err := editMultilib(tc.in, tc.on)
			if err != nil || got != tc.want || current != tc.current {
				t.Fatalf("%q %v %v", got, current, err)
			}
		})
	}
	for _, bad := range []string{"[core]", yes + no, strings.Replace(no, "#[multilib]", "[multilib]", 1), yes + "\n[multilib]"} {
		if _, _, err := editMultilib(bad, true); err == nil {
			t.Errorf("accepted %q", bad)
		}
	}
	path := filepath.Join(t.TempDir(), "pacman.conf")
	if err := os.WriteFile(path, []byte(no), 0644); err != nil {
		t.Fatal(err)
	}
	if err := replaceConfig(path, []byte(no), []byte(yes)); err != nil {
		t.Fatal(err)
	}
	if read(path) != yes || read(path+".kiln.bak") != no {
		t.Fatal("wrong config or backup")
	}
}
