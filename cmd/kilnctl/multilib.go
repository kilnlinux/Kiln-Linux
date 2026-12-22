package main

import (
	"bytes"
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"strings"
)

var mirrorList = regexp.MustCompile(`^Include\s*=\s*/etc/pacman\.d/mirrorlist$`)

// Only toggle a complete stock block. Never activate a commented custom server.
func editMultilib(data string, on bool) (string, bool, error) {
	lines := strings.Split(data, "\n")
	header, include := -1, -1
	inside, current := false, false
	for i, line := range lines {
		raw := strings.TrimSpace(line)
		active := !strings.HasPrefix(raw, "#")
		body := strings.TrimSpace(strings.TrimPrefix(raw, "#"))
		body, _, _ = strings.Cut(body, "#")
		body = strings.TrimSpace(body)
		if body == "" {
			continue
		}
		if strings.HasPrefix(body, "[") && strings.HasSuffix(body, "]") {
			if body == "[multilib]" {
				if header >= 0 {
					return "", false, fmt.Errorf("duplicate [multilib] sections")
				}
				header, current, inside = i, active, true
			} else if active || !current {
				inside = false
			}
			continue
		}
		if !inside {
			continue
		}
		if mirrorList.MatchString(body) && include < 0 && active == current {
			include = i
			continue
		}
		if active {
			return "", false, fmt.Errorf("unexpected directive in [multilib] at line %d", i+1)
		}
	}
	if include < 0 {
		return "", false, fmt.Errorf("missing standard [multilib] block or mirrorlist include")
	}
	if current != on {
		for _, i := range []int{header, include} {
			line := lines[i]
			if on {
				lines[i] = strings.Replace(line, "#", "", 1)
			} else {
				indent := len(line) - len(strings.TrimLeft(line, " \t"))
				lines[i] = line[:indent] + "#" + line[indent:]
			}
		}
	}
	return strings.Join(lines, "\n"), current, nil
}

func replaceConfig(path string, old, next []byte) error {
	info, err := os.Lstat(path)
	if err != nil {
		return err
	}
	if !info.Mode().IsRegular() {
		return fmt.Errorf("%s must be a regular file", path)
	}
	write := func(dst string, data []byte) error {
		f, err := os.CreateTemp(filepath.Dir(path), ".kiln-*")
		if err != nil {
			return err
		}
		defer os.Remove(f.Name())
		if _, err = f.Write(data); err == nil {
			err = f.Chmod(info.Mode().Perm())
		}
		if err == nil {
			err = f.Sync()
		}
		closeErr := f.Close()
		if err != nil {
			return err
		}
		if closeErr != nil {
			return closeErr
		}
		return os.Rename(f.Name(), dst)
	}
	latest, err := os.ReadFile(path)
	if err != nil {
		return err
	}
	if !bytes.Equal(latest, old) {
		return fmt.Errorf("%s changed, try again", path)
	}
	if err := write(path+".kiln.bak", old); err != nil {
		return err
	}
	return write(path, next)
}
