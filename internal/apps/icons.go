package apps

import (
	"os"
	"path/filepath"
	"slices"
	"strings"
)

// Icons orders candidates for Qt, which knows the user's active icon theme.
// Arch names cached icons <package>_<icon> and ships JPEG XL or PNG.
func (a App) Icons(root string) []string {
	names := slices.Clone(a.IconNames)
	for _, name := range append([]string{a.ID}, a.Packages...) {
		if !slices.Contains(names, name) {
			names = append(names, name)
		}
	}
	candidates := slices.Clone(names)
	for _, pkg := range a.Packages {
		for _, name := range names {
			if strings.ContainsAny(pkg+name, "/\\") {
				continue
			}
			for _, size := range []string{"64x64", "128x128", "48x48"} {
				for _, ext := range []string{".jxl", ".png"} {
					path := filepath.Join(root, "archlinux-arch-extra", size, pkg+"_"+name+ext)
					if info, err := os.Stat(path); err == nil && info.Mode().IsRegular() {
						return append(candidates, path, "application-x-executable")
					}
				}
			}
		}
	}
	return append(candidates, "application-x-executable")
}
