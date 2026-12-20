// Package kernels knows which Arch kernels distroctl manages and which one runs.
package kernels

import "strings"

// Known kernels, all in Arch core/extra. Only these names are accepted.
// linux-kiln comes from Kiln's own repository (see packages/linux-kiln).
var Known = []string{"linux", "linux-kiln", "linux-lts", "linux-zen", "linux-hardened"}

// Offered reports whether a kernel can be installed with these pacman repos.
// linux-kiln needs the kiln repo, which is not hosted yet; the rest are in core/extra.
func Offered(name string, repos []string) bool {
	if name == "linux-kiln" {
		for _, r := range repos {
			if r == "kiln" {
				return true
			}
		}
		return false
	}
	return true
}

func IsKnown(name string) bool {
	for _, k := range Known {
		if k == name {
			return true
		}
	}
	return false
}

// Running maps a kernel release (uname -r) to its package name.
func Running(release string) string {
	for _, suffix := range []string{"kiln", "lts", "zen", "hardened"} {
		if strings.HasSuffix(release, "-"+suffix) || strings.Contains(release, "-"+suffix+"-") {
			return "linux-" + suffix
		}
	}
	if strings.Contains(release, "-arch") {
		return "linux"
	}
	return "" // not an Arch kernel we manage (custom or foreign build)
}

// CanRemove refuses removing the running kernel or the last installed one.
func CanRemove(name, running string, installed []string) string {
	if name == running {
		return "it is the running kernel; boot another kernel first"
	}
	n := 0
	for _, k := range installed {
		if k != name {
			n++
		}
	}
	if n == 0 {
		return "it is the only installed kernel"
	}
	return ""
}
