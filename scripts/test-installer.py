"""Check installer wiring and desktop choices without starting Calamares."""
import re
import runpy
import subprocess
import sys
from pathlib import Path
from tempfile import TemporaryDirectory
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
steps = [line.split("#")[0].strip() for line in jobs]
assert steps.index("- shellprocess@cleanup") < steps.index("- packages")
packages_config = (config / "modules/packages.conf").read_text().splitlines()
for setting in ("skip_if_no_internet", "update_db", "update_system"):
    assert f"{setting}: true" in packages_config
postinstall = (root / "usr/local/lib/installer/postinstall").read_text()
command, = re.findall(r"^sed -i .* /etc/pacman\.conf$", postinstall, re.M)
with TemporaryDirectory() as directory:
    conf = Path(directory) / "pacman.conf"
    original = (root.parent / "pacman.conf").read_text()
    conf.write_text(original)
    for _ in range(2):
        subprocess.run(["bash", "-ec", command.replace("/etc/pacman.conf", "pacman.conf")],
                       cwd=directory, check=True)
        assert conf.read_text() == original.replace("#[multilib]\n#Include", "[multilib]\nInclude")
        assert "\n[multilib]\nInclude = /etc/pacman.d/mirrorlist" in conf.read_text()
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
with TemporaryDirectory() as directory:
    boot = Path(directory)
    (boot / "grub").mkdir()
    menu = boot / "grub/grub.cfg"
    menu.write_text("  linux /boot/vmlinuz-linux-kiln root=UUID=test\n")
    (boot / "vmlinuz-linux").write_text("kernel")
    guard, command = command.split("fs=$(stat", 1)
    command = "fs=$(stat" + command
    guard = guard.replace("/boot/", directory + "/")
    def boot_ok():
        return subprocess.run(["sh", "-c", stubs + """
grub-script-check() { :; }
grep() { /usr/bin/grep "$@"; }
""" + guard], capture_output=True).returncode == 0
    assert not boot_ok()
    (boot / "initramfs-linux.img").write_text("initramfs")
    assert not boot_ok()
    menu.write_text("  linux /boot/vmlinuz-linux root=UUID=test\n")
    assert boot_ok()
assert ">" not in command
for fs in ("ext2/ext3", "btrfs"):
    output = subprocess.check_output(["sh", "-c", f"fs={fs}\n" + stubs + command], text=True)
    if fs == "btrfs":
        assert "create-config /" in output and "enable snapper-cleanup.timer" in output
        assert "Operation = Upgrade" in output and "When = PreTransaction" in output
        assert "AbortOnFail" in output
    else:
        assert not output
