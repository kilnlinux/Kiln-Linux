package profiles

import "testing"

const sample = `* performance:
    CpuDriver:	amd_pstate
    Degraded:   no

  balanced:
    CpuDriver:	amd_pstate
    PlatformDriver:	placeholder

  power-saver:
    CpuDriver:	amd_pstate
    PlatformDriver:	placeholder
`

func TestParse(t *testing.T) {
	ps := Parse(sample)
	if len(ps) != 3 || ps[0].ID != "powersave" || ps[2].ID != "performance" {
		t.Fatalf("got %+v", ps)
	}
	if ps[0].Active || ps[1].Active || !ps[2].Active {
		t.Errorf("wrong active profile: %+v", ps)
	}
	// Without performance support the daemon lists only two profiles.
	if ps := Parse("  power-saver:\n* balanced:\n"); len(ps) != 2 || !ps[1].Active {
		t.Errorf("two-profile machine: %+v", ps)
	}
}

func TestDaemon(t *testing.T) {
	if Daemon("powersave") != "power-saver" || Daemon("power-saver") != "power-saver" || Daemon("turbo") != "" {
		t.Error("name mapping")
	}
}
