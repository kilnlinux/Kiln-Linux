import libcalamares


def run():
    storage = libcalamares.globalstorage
    if storage.value("hasInternet"):
        return None
    operations = storage.value("packageOperations") or []
    if any(op.get("install") or op.get("try_install") for op in operations):
        return (
            "Extra desktops require internet access.",
            "No partitions have been changed. Connect to the internet and restart "
            "the installer, or deselect all extra desktops to install Plasma offline.",
        )
    return None
