# patches/

The product delta, nothing else. Files here are `git format-patch` output,
applied in numeric order with `git am` when a release is cut
(`scripts/release.sh`) and when the weekly bump job tests compatibility
with a new upstream tag.

## Conventions

- Name: `NNNN-short-slug.patch`, numbered from `0001`, zero-padded to 4.
- One logical change per patch. If a change needs follow-up fixes, prefer
  squashing into the original rather than stacking correction patches.
- Commit message: what + why + upstream issue refs (`#12345`). These messages
  ARE the review log for the delta.
- Every patch must leave the workspace building: `cargo build --locked -p codex-cli`
  and relevant crate tests (`just test -p <crate>`) before it lands here.
- Renumbering after an insert is fine; the order in this directory is the
  only thing that matters.

## Regenerating the series from a release tag

```sh
git diff rust-vX.Y.Z..rust-vX.Y.Z-nw.N -- codex-rs > /tmp/full.diff   # audit view
# authoritative per-patch list lives in git log of the release tag:
git log --reverse --format='%h %s' rust-vX.Y.Z..rust-vX.Y.Z-nw.N
```

An empty directory here = pristine baseline release (nw.0).