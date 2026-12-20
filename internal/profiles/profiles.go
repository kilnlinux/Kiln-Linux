// Package profiles switches power profiles through power-profiles-daemon,
// the same service Plasma's battery applet uses.
package profiles

import (
	"bufio"
	"strings"
)

// Profile is one power-profiles-daemon profile; ID is Kiln's name for it.
type Profile struct {
	ID     string `json:"id"`
	Name   string `json:"name"`
	Active bool   `json:"active"`
}

// Kiln's short names for the daemon's profiles, in display order.
var names = []struct{ id, daemon, name string }{
	{"powersave", "power-saver", "Power Saver"},
	{"balanced", "balanced", "Balanced"},
	{"performance", "performance", "Performance"},
}

// Parse reads `powerprofilesctl list`: one "[*] name:" line per available
// profile, the active one starred, followed by indented details.
func Parse(out string) []Profile {
	found := map[string]bool{}
	active := ""
	sc := bufio.NewScanner(strings.NewReader(out))
	for sc.Scan() {
		line := sc.Text()
		if !strings.HasSuffix(line, ":") || strings.HasPrefix(line, "    ") {
			continue // detail lines are indented and contain a value
		}
		name := strings.TrimSuffix(strings.TrimSpace(line), ":")
		if strings.HasPrefix(name, "* ") {
			name = strings.TrimPrefix(name, "* ")
			active = name
		}
		found[name] = true
	}
	ps := []Profile{}
	for _, n := range names {
		if found[n.daemon] {
			ps = append(ps, Profile{n.id, n.name, n.daemon == active})
		}
	}
	return ps
}

// Daemon maps a Kiln profile name (or the daemon's own name) to the daemon's.
func Daemon(id string) string {
	for _, n := range names {
		if id == n.id || id == n.daemon {
			return n.daemon
		}
	}
	return ""
}
