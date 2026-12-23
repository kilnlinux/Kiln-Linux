"""Check installer wiring and desktop choices without starting Calamares."""
import re
import runpy
import subprocess
import sys
from pathlib import Path
from types import SimpleNamespace

root = Path(__file__).resolve().parents[1] / "archiso/airootfs"
config = root / "etc/calamares"
settings = (config / "settings.conf").read_text()
for filename in re.findall(r"config: (shellprocess-\S+)", settings):
    script = (config / "modules" / filename).read_text()
    assert not re.search(r"\$[a-zA-Z_]", script), filename
    for helper in re.findall(r"/usr/local/lib/installer/[a-z]+", script):
        subprocess.run(["bash", "-n", root / helper[1:]], check=True)

jobs = settings.split("  - exec:", 1)[1].splitlines()
assert jobs.index("      - desktopcheck") < jobs.index("      - partition")
module = root / "usr/lib/calamares/modules/desktopcheck"
assert (module / "module.desc").is_file()
storage = {}
sys.modules["libcalamares"] = SimpleNamespace(globalstorage=SimpleNamespace(value=storage.get))
check = runpy.run_path(str(module / "main.py"))["run"]
for online in (True, False):
    storage["hasInternet"] = online
    for packages in ([], ["gnome"]):
        storage["packageOperations"] = [{"install": packages}]
        assert bool(check()) == (bool(packages) and not online)

assert jobs.index("      - bootloader") < jobs.index("      - shellprocess@snapshots") < jobs.index("      - umount")
command = (root / "usr/local/lib/installer/snapshots").read_text()
# Stub system changes and capture the generated hook on stdout.
stubs = """
PATH=/nonexistent
cat() { /usr/bin/cat; }
rm() { :; }
stat() { echo "$fs"; }
snapper() { echo "$*"; }
systemctl() { echo "$*"; }
install() { :; }
"""
command = command.replace("cat > /etc/pacman.d/hooks/00-kiln-snapshot.hook", "cat")
assert ">" not in command
for fs in ("ext2/ext3", "btrfs"):
    output = subprocess.check_output(["sh", "-c", f"fs={fs}\n" + stubs + command], text=True)
    if fs == "btrfs":
        assert "create-config /" in output and "enable snapper-cleanup.timer" in output
        assert "Operation = Upgrade" in output and "When = PreTransaction" in output
        assert "AbortOnFail" in output
    else:
        assert not output
