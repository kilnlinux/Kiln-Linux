package main

import (
	"fmt"
	"os"
	"path/filepath"
	"strings"
	"testing"
)

func TestReadChanges(t *testing.T) {
	path := filepath.Join(t.TempDir(), "pacman.log")
	var log strings.Builder
	for i := 0; i < 101; i++ {
		fmt.Fprintf(&log, "[%d] [ALPM] upgraded linux (1 -> 2)\n", i)
	}
	log.WriteString("[102] [PACMAN] Running private command\n[103] [ALPM] transaction completed\n")
	if err := os.WriteFile(path, []byte(log.String()), 0600); err != nil {
		t.Fatal(err)
	}
	got, err := readChanges(path)
	if err != nil || len(got) != 100 || !strings.HasPrefix(got[0], "[100]") || !strings.HasPrefix(got[99], "[1]") {
		t.Fatalf("%v %v", got, err)
	}
}
