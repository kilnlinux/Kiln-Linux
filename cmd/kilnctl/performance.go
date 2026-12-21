package main

import (
	"flag"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"strconv"
	"strings"

	"kiln/internal/system"
)

// perfStatus is what `kilnctl performance` reports. Read-only.
type perfStatus struct {
	Kernel    string `json:"kernel"`
	ZramBytes int64  `json:"zram_bytes"` // active zram swap, 0 if none
	Scheduler string `json:"scheduler"`  // active sched_ext scheduler, "" if none
	Oomd      bool   `json:"oomd"`       // systemd-oomd is running
}

func performanceCmd(args []string) error {
	if len(args) != 0 {
		return flag.ErrHelp
	}
	s := readPerf("/")
	s.Kernel = system.ReadInfo().Kernel
	s.Oomd = exec.Command("systemctl", "is-active", "--quiet", "systemd-oomd.service").Run() == nil
	return emit(s, func() {
		zram, sched, oomd := "off", s.Scheduler, "off"
		if s.ZramBytes > 0 {
			zram = human(s.ZramBytes)
		}
		if sched == "" {
			sched = "none (kernel default)"
		}
		if s.Oomd {
			oomd = "on"
		}
		fmt.Printf("Kernel:        %s\nzram swap:     %s\nsched_ext:     %s\nsystemd-oomd:  %s\n", s.Kernel, zram, sched, oomd)
	})
}

// readPerf reads the parts that live in /proc and /sys under root.
func readPerf(root string) perfStatus {
	var s perfStatus
	if b, err := os.ReadFile(filepath.Join(root, "proc/swaps")); err == nil {
		for _, l := range strings.Split(string(b), "\n") {
			if f := strings.Fields(l); len(f) >= 3 && strings.HasPrefix(f[0], "/dev/zram") {
				kib, _ := strconv.ParseInt(f[2], 10, 64)
				s.ZramBytes += kib * 1024
			}
		}
	}
	// The file exists only while a scheduler is loaded.
	if b, err := os.ReadFile(filepath.Join(root, "sys/kernel/sched_ext/root/ops")); err == nil {
		s.Scheduler = schedName(strings.TrimSpace(string(b)))
	}
	return s
}

// schedName turns the kernel's name, "lavd_1.1.5_x86_64_unknown_linux_gnu",
// into the program's: "scx_lavd".
func schedName(ops string) string {
	if ops == "" {
		return ""
	}
	parts := strings.Split(strings.TrimPrefix(ops, "scx_"), "_")
	for i, p := range parts {
		if i > 0 && p != "" && p[0] >= '0' && p[0] <= '9' {
			parts = parts[:i]
			break
		}
	}
	return "scx_" + strings.Join(parts, "_")
}
