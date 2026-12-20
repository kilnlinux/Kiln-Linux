
- linux-kiln is only offered when a `[kiln]` repository is in pacman.conf. None is hosted yet, so on the ISO and installed systems Kiln Hub and `distroctl kernel list` hide it, and `kernel install linux-kiln` refuses. It is still installed by the ISO build when the local repo has it.
