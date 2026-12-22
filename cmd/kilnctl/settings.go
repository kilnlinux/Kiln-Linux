package main

import (
	"flag"
	"fmt"
	"os"
	"os/exec"
	"strings"

	"kiln/internal/modules"
	"kiln/internal/system"
)

func settingStatus(on bool, last string) error {
	return emit(map[string]any{"enabled": on, "last": last}, func() {
		fmt.Println("Enabled:", on)
		if last != "" {
			fmt.Println("Last triggered:", last)
		}
	})
}

func settingsCmd(args []string) error {
	if args[0] == "repo" {
		if len(args) != 3 || args[2] != "multilib" {
			return flag.ErrHelp
		}
	} else if len(args) != 2 {
		return flag.ErrHelp
	}
	action := args[1]
	if action != "status" && action != "enable" && action != "disable" {
		return flag.ErrHelp
	}
	on := action == "enable"
	if args[0] == "notify" {
		return notify(action)
	}
	if args[0] == "repo" {
		return multilib(action)
	}
	installed, err := system.Installed()
	if err != nil {
		return err
	}
	if action == "status" {
		return settingStatus(installed["paru"], "")
	}
	if on == installed["paru"] {
		return nil
	}
	if on {
		fmt.Println("Install kiln/paru with a full system upgrade. Anyone can upload AUR packages. Review build files before running them.")
	} else {
		fmt.Println("Remove paru and any unneeded dependencies.")
	}
	if err := preflight(); err != nil {
		return err
	}
	if err := confirm(); err != nil || dryRun {
		return err
	}
	if on {
		return system.Install([]string{"kiln/paru"})
	}
	return system.Remove([]string{"paru"})
}

func notify(action string) error {
	const unit = "kiln-update-notify.timer"
	run := func(args ...string) (string, error) {
		b, err := exec.Command("systemctl", append([]string{"--user"}, append(args, unit)...)...).CombinedOutput()
		s := strings.TrimSpace(string(b))
		if err != nil {
			return "", fmt.Errorf("systemctl --user: %w: %s", err, s)
		}
		return s, nil
	}
	switch action {
	case "status":
		s, err := run("show", "-p", "UnitFileState", "-p", "LastTriggerUSec")
		if err != nil {
			return err
		}
		props := map[string]string{}
		for _, line := range strings.Split(s, "\n") {
			k, v, _ := strings.Cut(line, "=")
			props[k] = v
		}
		state := props["UnitFileState"]
		if state == "" {
			return fmt.Errorf("%s unavailable", unit)
		}
		return settingStatus(state == "enabled" || state == "enabled-runtime", props["LastTriggerUSec"])
	case "enable":
		if dryRun {
			fmt.Println("Unmask and start", unit)
			return nil
		}
		if _, err := run("unmask"); err != nil {
			return err
		}
		_, err := run("enable", "--now")
		return err
	default:
		if dryRun {
			fmt.Println("Mask and stop", unit)
			return nil
		}
		_, err := run("mask", "--now")
		return err
	}
}

func multilib(action string) error {
	const path = "/etc/pacman.conf"
	data, err := os.ReadFile(path)
	if err != nil {
		return err
	}
	on := action == "enable"
	edited, current, err := editMultilib(string(data), on)
	if err != nil {
		return err
	}
	if action == "status" {
		return settingStatus(current, "")
	}
	if current == on {
		return nil
	}
	if err := preflight(); err != nil {
		return err
	}
	if !on {
		var st modules.State
		if err := system.LoadState(statePath, &st); err != nil {
			return err
		}
		if _, ok := st.Enabled["gaming"]; ok {
			return refused{fmt.Errorf("disable the gaming module before disabling multilib")}
		}
		pkgs, err := system.Installed()
		if err != nil {
			return err
		}
		for name := range pkgs {
			if strings.HasPrefix(name, "lib32-") {
				return refused{fmt.Errorf("cannot disable multilib while %s is installed", name)}
			}
		}
	}
	fmt.Println(action, "[multilib] in", path)
	if on {
		fmt.Println("Run a full upgrade (pacman -Syu)")
	}
	if err := confirm(); err != nil || dryRun {
		return err
	}
	if err := replaceConfig(path, data, []byte(edited)); err != nil {
		return err
	}
	if on {
		return system.Upgrade()
	}
	return nil
}
