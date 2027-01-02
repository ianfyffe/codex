# Fork operating model

Personal, reviewed fork of [openai/codex](https://github.com/openai/codex).
The product delta vs upstream lives **only** in `fork-patches/` (a `git am` series);
everything else in this repo is inert scaffolding (workflows, scripts, docs)
that never affects the compiled binary.

## Lineage & tags

- Upstream stable releases are tagged `rust-vX.Y.Z` (alphas are never baselined).
- Fork releases are tagged `rust-vX.Y.Z-nw.N`:
  - base `rust-vX.Y.Z` = the exact upstream release we build on
  - `nw.N` = our revision number; **N=0 is the pristine baseline** (zero patches)
- A release tag's tree == upstream tag tree + `fork-patches/*.patch` (applied in
  numeric order) + the scaffolding overlay copied by `scripts/release.sh`.
- Release tags carry their own lineage (they do not descend from `main`).
  `main` carries the scaffolding + patch *files* + the bump history; the tag
  is the buildable artifact. This split keeps `git diff <upstream-tag>..<tag>`
  = exactly the shipped delta.

## Adding a reviewed change

1. Branch off `main`, make the change, test it (`just test -p <crate>`).
2. Export it as the next sequential patch file:
   `git format-patch -1 -o fork-patches/` → rename to `NNNN-short-slug.patch`.
   One logical change per patch; the commit message must say *why*.
3. Record it in `PATCHES.md` (what/why/upstream issue refs).
4. Cut a release: `scripts/release.sh rust-vX.Y.Z <N+1>` → review the tag →
   `git push origin <tag>` → CI builds, attests, and publishes.

## Bumping to a new upstream release

- Manual only: every upstream bump is reviewed before release. Run
  `scripts/release.sh <new-upstream-tag> 0` (revision resets per base); a patch
  reject is the review signal that upstream assumptions moved.
- No automated upstream-bump workflow; upstream workflows are pruned from tag
  trees (only `.github/workflows/fork-release.yml` is kept).

## Artifacts & install

On tag, `.github/workflows/fork-release.yml` builds `--locked --release`
(pinned toolchain from `rust-toolchain.toml`), packages, and attests
(SLSA build provenance — upstream doesn't do this; we can):

| Artifact | Runner | Notes |
|---|---|---|
| `codex-x86_64-unknown-linux-musl.tar.gz` | hosted ubuntu | static, portable across distros |
| `codex-aarch64-unknown-linux-gnu.tar.gz` | **self-hosted** (`codex-builder` label) | the review machine |
| `codex-aarch64-apple-darwin.tar.gz` | hosted macos | ⚠️ private-repo macOS minutes bill 10×; tag-triggered only |

Install on any machine:

```sh
CODEX_FORK_REPO=<owner>/codex scripts/install.sh [tag]   # default: latest release
```

Verify provenance of a downloaded artifact:

```sh
gh attestation verify codex-<target>.tar.gz -R <owner>/codex
```

## Self-hosted aarch64 runner

Repo → Settings → Actions → Runners → New self-hosted runner, labels:
`codex-builder`. On the build machine run the printed `config.sh --url … --token …`
as the user that owns `~/.cargo` (the build needs the pinned toolchain;
`~/.cargo/git` dep cache makes rebuilds fast). Release builds take ~1h on
8 cores; disk headroom ≥ 10 GB needed under the workspace.

## Ground rules

- **Keep the fork public.** Flipping a public fork to private wedges the repo
  in GitHub's migration limbo ("moving to a newer, better home") — known bug,
  recovery anywhere from minutes to 4+ days/support tickets (community
  discussions #207992, #191107, #211698). Cost us a zombie repo and a name
  squatter on 2027-01-01. The delta being public is acceptable: the review
  log is the point.
- Builds are always `--locked` (committed `Cargo.lock`); no dependency drift.
- No force-pushes to `main`; bumps land via PR.
- Config-level customizations (model providers, analytics off, profiles) do
  NOT belong in the fork — keep them in the reviewed dotfiles/config bundle.
  The fork is for code deltas only; the smaller the delta, the cheaper the sync.