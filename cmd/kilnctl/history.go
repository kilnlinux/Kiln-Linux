package main

import (
	"bufio"
	"fmt"
	"os"
	"slices"
	"strings"
)

// Only ALPM package changes belong in the report. Command lines may contain private arguments.
func history(path string) error {
	changes, err := readChanges(path)
	if err != nil {
		return err
	}
	return emit(changes, func() {
		for _, line := range changes {
			fmt.Println(line)
		}
	})
}

func readChanges(path string) ([]string, error) {
	f, err := os.Open(path)
	if err != nil {
		return nil, err
	}
	defer f.Close()
	changes := []string{}
	sc := bufio.NewScanner(f)
	sc.Buffer(nil, 4<<20)
	for sc.Scan() {
		line := sc.Text()
		_, entry, ok := strings.Cut(line, "] [ALPM] ")
		if !ok {
			continue
		}
		action, _, _ := strings.Cut(entry, " ")
		switch action {
		case "installed", "removed", "upgraded", "downgraded", "reinstalled":
			changes = append(changes, line)
			if len(changes) > 100 {
				changes = changes[1:]
			}
		}
	}
	if err := sc.Err(); err != nil {
		return nil, err
	}
	slices.Reverse(changes)
	return changes, nil
}
