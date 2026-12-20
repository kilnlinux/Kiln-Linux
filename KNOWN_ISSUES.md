
- The `[kiln]` repository is not published yet (needs `make keygen` and `make publish`). Until it is, ISOs ship without it, Kiln's packages get no updates on installed systems, and Kiln Hub hides linux-kiln.
- Publishing replaces the database with `gh release upload --clobber`, which deletes before uploading: a `pacman -Sy` in that second fails and works on retry.
