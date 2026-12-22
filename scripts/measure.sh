#!/usr/bin/env bash
# Performance numbers from an installed system, for before/after comparison.
# Read-only: changes nothing on the system, needs no root, takes about a minute.
# Run it 2 minutes after logging in, with no apps open but the terminal:
#   bash measure.sh | tee before.txt
set -uo pipefail
export LC_ALL=C

section() { printf '\n== %s\n' "$1"; }
seconds() { awk -v a="$1" -v b="$2" 'BEGIN { printf "%.1f s\n", b - a }'; }

section "System"
. /etc/os-release
echo "$PRETTY_NAME, kernel $(uname -r), $(nproc) CPUs, up $(cut -d. -f1 /proc/uptime) s"

section "Boot time"
systemd-analyze time 2>&1
systemd-analyze blame --no-pager 2>/dev/null | head -8

section "Memory at idle (MiB), three samples 10 s apart"
for i in 1 2 3; do
    [[ $i == 1 ]] || sleep 10
    free -m | awk -v h="$i" 'NR == 1 && h == 1 || NR > 1'
done

section "zram"
zramctl
sysctl vm.swappiness vm.page-cluster

section "Services"
for u in systemd-oomd.service reflector.timer scx.service; do
    printf '%-22s %s\n' "$u" "$(systemctl is-active "$u" 2>/dev/null)"
done
printf '%-22s %s\n' "sched_ext" "$(cat /sys/kernel/sched_ext/root/ops 2>/dev/null || echo none)"
printf '%-22s %s\n' "ntsync" "$([[ -e /dev/ntsync ]] && echo loaded || echo "not loaded")"
command -v balooctl6 >/dev/null && balooctl6 indexSize 2>/dev/null | head -4

# A real -Syu needs root and changes the system. This times its download step
# for the databases, into a scratch directory, then plans the upgrade.
section "pacman: refresh databases and plan an upgrade"
db=$(mktemp -d)
trap 'rm -rf "$db"' EXIT
ln -s /var/lib/pacman/local "$db/local"
if command -v fakeroot >/dev/null; then
    t0=$EPOCHREALTIME
    if timeout 60 fakeroot -- pacman -Sy --dbpath "$db" --logfile /dev/null --disable-sandbox >/dev/null 2>&1; then
        t1=$EPOCHREALTIME
        echo "refresh:   $(seconds "$t0" "$t1")"
        n=$(pacman -Sup --print-format %n --dbpath "$db" 2>/dev/null | wc -l)
        echo "plan:      $(seconds "$t1" "$EPOCHREALTIME") ($n packages)"
    else
        echo "refresh failed or took over 60 s"
    fi
else
    echo "fakeroot not installed, skipped"
fi
echo "mirrors:   $(grep -c '^Server' /etc/pacman.d/mirrorlist), first: $(grep -m1 '^Server' /etc/pacman.d/mirrorlist)"
