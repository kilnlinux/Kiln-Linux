package system

import (
	"io"
	"os"
	"strings"
	"testing"
)

// capture swaps os.Stdout and os.Stderr for pipes while f runs.
func capture(t *testing.T, f func()) (stdout, stderr string) {
	t.Helper()
	or, ow, _ := os.Pipe()
	er, ew, _ := os.Pipe()
	oldOut, oldErr := os.Stdout, os.Stderr
	os.Stdout, os.Stderr = ow, ew
	f()
	os.Stdout, os.Stderr = oldOut, oldErr
	ow.Close()
	ew.Close()
	o, _ := io.ReadAll(or)
	e, _ := io.ReadAll(er)
	return string(o), string(e)
}

func TestRunKeepsToolOutputOffStdout(t *testing.T) {
	out, errOut := capture(t, func() {
		if err := run("sh", "-c", "echo from-stdout; echo from-stderr >&2"); err != nil {
			t.Error(err)
		}
	})
	if out != "" {
		t.Fatalf("tool output leaked to stdout (would corrupt --json): %q", out)
	}
	if !strings.Contains(errOut, "from-stdout") || !strings.Contains(errOut, "from-stderr") {
		t.Fatalf("tool output missing from stderr: %q", errOut)
	}
}

func TestParseRequiredBy(t *testing.T) {
	qi := `Name            : cups
Version         : 2.4-1
Required By     : cups-filters  user-app
Optional For    : gtk3

Name            : tool
Required By     : None
`
	m := parseRequiredBy(qi)
	if strings.Join(m["cups"], ",") != "cups-filters,user-app" || len(m) != 1 {
		t.Fatalf("%v", m)
	}
}
