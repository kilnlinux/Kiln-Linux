package main

import (
	"flag"
	"fmt"
	"io"
	"os"
	"slices"
	"strings"

	"kiln/internal/kernels"
	"kiln/internal/system"
)

func updateCmd(args []string) error {
	switch {
	case len(args) == 1 && args[0] == "check":
		ups, err := system.CheckUpdates()
		if err != nil {
			return err
		}
		return emit(ups, func() { printUpdates(os.Stdout, ups) })
	case len(args) == 0, len(args) == 1 && args[0] == "apply":
		return updateApply()
	}
	return flag.ErrHelp
}

// updateReport is what `update --json` prints: once, before anything runs with
// --dry-run, otherwise at the end.
type updateReport struct {
	Updates  []system.Update `json:"updates"`
	Kernels  []string        `json:"kernels"`  // kernels among the updates
	Snapshot bool            `json:"snapshot"` // snap-pac takes one before and after
	DryRun   bool            `json:"dry_run"`
	After    *kernels.Health `json:"after,omitempty"` // not with --dry-run
}

func newUpdateReport(ups []system.Update, snapshot, dry bool) updateReport {
	r := updateReport{Updates: ups, Kernels: []string{}, Snapshot: snapshot, DryRun: dry}
	for _, u := range ups {
		if slices.Contains(kernels.Known, u.Name) {
			r.Kernels = append(r.Kernels, u.Name)
		}
	}
	return r
}

func printUpdates(w io.Writer, ups []system.Update) {
	if len(ups) == 0 {
		fmt.Fprintln(w, "System is up to date.")
	}
	for _, u := range ups {
		fmt.Fprintf(w, "%-32s %s -> %s\n", u.Name, u.From, u.To)
	}
}

func (r updateReport) printPlan(w io.Writer) {
	printUpdates(w, r.Updates)
	if len(r.Updates) == 0 {
		return
	}
	fmt.Fprintf(w, "\nPackages:  %d (pacman -Syu)\n", len(r.Updates))
	if len(r.Kernels) > 0 {
		fmt.Fprintf(w, "Kernel:    %s; restart afterwards\n", strings.Join(r.Kernels, ", "))
	}
	if r.Snapshot {
		fmt.Fprintln(w, "Snapshot:  before and after, in the boot menu if you need to go back")
	} else {
		fmt.Fprintln(w, "Snapshot:  none (needs a Btrfs install with snapper and snap-pac)")
	}
}

func updateApply() error {
	if err := preflight(); err != nil { // root, pacman lock; skipped with --dry-run
		return err
	}
	ups, err := system.CheckUpdates()
	if err != nil {
		return err
	}
	r := newUpdateReport(ups, system.SnapshotsOn(), dryRun)
	if dryRun {
		return emit(r, func() { r.printPlan(os.Stdout) })
	}
	w := io.Writer(os.Stdout)
	if jsonOut {
		w = os.Stderr // stdout carries only the report
	}
	r.printPlan(w)
	if len(ups) > 0 {
		if err := confirm(); err != nil {
			return err
		}
		if err := system.Upgrade(); err != nil {
			return err
		}
	}
	h, err := kernels.Check("/", system.ReadInfo().Kernel)
	if err != nil {
		return fmt.Errorf("checking the installed kernels: %w", err)
	}
	r.After = &h
	if err := emit(r, func() {
		if len(ups) > 0 {
			fmt.Println("\nUpdate finished.")
		}
		if h.RebootNeeded && len(h.Problems) == 0 {
			fmt.Println("Restart to use the new kernel; until then, new devices may not work.")
		}
	}); err != nil {
		return err
	}
	if len(h.Problems) > 0 {
		return fmt.Errorf("do not restart yet, the system may not boot: %s\nTry: sudo mkinitcpio -P, then kilnctl update",
			strings.Join(h.Problems, "; "))
	}
	return nil
}
