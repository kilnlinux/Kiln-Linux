package main

import (
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strings"

	"kiln/internal/kernels"
	"kiln/internal/system"
)

func checkBoot(dir string, installed map[string]bool) []string {
	var issues []string
	found := false
	for _, name := range kernels.Known {
		if !installed[name] {
			continue
		}
		found = true
		for _, file := range []string{"vmlinuz-" + name, "initramfs-" + name + ".img"} {
			path := filepath.Join(dir, file)
			info, err := os.Stat(path)
			if err != nil {
				issues = append(issues, err.Error())
			} else if !info.Mode().IsRegular() || info.Size() == 0 {
				issues = append(issues, path+" is empty or not a regular file")
			}
		}
	}
	if !found {
		issues = append(issues, "No Kiln-managed kernel installed")
	}
	return issues
}

type diagnostic struct {
	Name   string   `json:"name"`
	Issues []string `json:"issues"`
}

func doctor() error {
	var results []diagnostic
	for _, cmd := range []struct {
		name, tool string
		args       []string
	}{
		{"Package database", "pacman", []string{"-Dk"}},
		{"Failed services", "systemctl", []string{"--failed", "--type=service", "--no-legend", "--no-pager", "--plain"}},
		{"Filesystem mounts", "findmnt", []string{"--verify", "--tab-file", "/etc/fstab"}},
	} {
		result := diagnostic{Name: cmd.name}
		out, err := exec.Command(cmd.tool, cmd.args...).CombinedOutput()
		detail := strings.TrimSpace(string(out))
		if err != nil {
			result.Issues = []string{strings.TrimSpace(err.Error() + " " + detail)}
		} else if cmd.tool == "systemctl" && detail != "" {
			result.Issues = strings.Split(detail, "\n")
		}
		results = append(results, result)
	}
	if _, err := os.Stat("/run/archiso"); os.IsNotExist(err) {
		installed, err := system.Installed()
		if err != nil {
			return err
		}
		results = append(results, diagnostic{"Kernel and initramfs files", checkBoot("/boot", installed)})
	}
	return emit(results, func() {
		for _, r := range results {
			if len(r.Issues) == 0 {
				fmt.Println("OK", r.Name)
			} else {
				fmt.Printf("%s\n  %s\n", r.Name, strings.Join(r.Issues, "\n  "))
			}
		}
	})
}
