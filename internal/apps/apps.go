// Package apps loads the curated app list Kiln Hub offers.
package apps

import (
	"fmt"

	"github.com/BurntSushi/toml"
)

type App struct {
	ID          string   `toml:"id" json:"id"`
	Name        string   `toml:"name" json:"name"`
	Category    string   `toml:"category" json:"category"`
	Description string   `toml:"description" json:"description"`
	Packages    []string `toml:"packages" json:"packages"`
	IconNames   []string `toml:"icons" json:"-"`
}

// Load reads and validates the list; ids are the only thing callers may pass
// to install/remove, so they must be unique and non-empty.
func Load(path string) ([]App, error) {
	var f struct {
		App []App `toml:"app"`
	}
	md, err := toml.DecodeFile(path, &f)
	if err != nil {
		return nil, err
	}
	if und := md.Undecoded(); len(und) > 0 {
		return nil, fmt.Errorf("%s: unknown keys %v", path, und)
	}
	seen := map[string]bool{}
	for _, a := range f.App {
		if a.ID == "" || a.Name == "" || len(a.Packages) == 0 {
			return nil, fmt.Errorf("%s: app %q needs id, name and packages", path, a.ID)
		}
		if seen[a.ID] {
			return nil, fmt.Errorf("%s: duplicate app id %q", path, a.ID)
		}
		seen[a.ID] = true
	}
	return f.App, nil
}

func Find(list []App, id string) (App, bool) {
	for _, a := range list {
		if a.ID == id {
			return a, true
		}
	}
	return App{}, false
}
