package apps

import (
	"os"
	"path/filepath"
	"slices"
	"testing"
)

func TestIcons(t *testing.T) {
	root := t.TempDir()
	a := App{ID: "browser", IconNames: []string{"org.example.Browser"}, Packages: []string{"launcher"}}
	theme := []string{"org.example.Browser", "browser", "launcher"}
	generic := "application-x-executable"
	if got := a.Icons(root); !slices.Equal(got, append(theme, generic)) {
		t.Fatal(got)
	}
	path := filepath.Join(root, "archlinux-arch-extra", "64x64", "launcher_org.example.Browser.jxl")
	if err := os.MkdirAll(filepath.Dir(path), 0755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(path, nil, 0644); err != nil {
		t.Fatal(err)
	}
	if got := a.Icons(root); !slices.Equal(got, append(theme, path, generic)) {
		t.Fatal(got)
	}
}
