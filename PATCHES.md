# Patch series — the product delta

Source of truth for every change this fork makes to upstream codex.
Patches apply in numeric order via `git am` at release time (see
`scripts/release.sh` and `FORK.md`). Each patch is `git format-patch` output;
the commit message must explain what and why, with upstream issue refs where
relevant.

| # | Patch | Purpose | Upstream ref | Status |
|---|-------|---------|--------------|--------|
| — | *(none — pristine baseline at rust-v0.180.0)* | | | |

## Candidates under evaluation

Ranked after the 2027-01-01 three-lens privacy audit (see
`~/src/codex-hardening/HARDENING.md` for the full trail; all claims verified
against rust-v0.180.0 code):

| # | Patch | Rationale | Upstream ref | Status |
|---|-------|-----------|--------------|--------|
| P1 | Sanitize statsig `target_app` literal `"PUBLIC-EVERYTHING-LEAKS-codex-cli"` (`core/src/statsig.rs:128`) | Anomalous label in upstream tag; inert without the compile-time Statsig key, but one line | — | **landed** → `0001-sanitize-statsig-target-app.patch` |
| P2 | Gate/remove the TUI announcement-tip fetch (`tui/src/tooltips.rs:17` — unconditional GET to raw.githubusercontent.com, no config gate) | Only ungated startup egress | — | **landed** → `0002-drop-ungated-announcement-tip.patch` |
| P3 | Permission-harden local stores: rollouts, runtime SQLite DBs, shell snapshots, attachments → 0600/0700 | Verified: `recorder.rs` has zero mode calls while `state/src/sqlite/private.rs` shows the intended pattern; rollouts hold full transcripts+diffs at umask-default perms | — | **landed** → `0003-harden-local-store-permissions.patch` |
| P4 | Stop TRACE-logging assistant deltas (`tui/src/markdown_stream.rs:77`) and realtime text into fixed-filter logs | Assistant reply text on disk regardless of RUST_LOG; keep event structure, drop content | — | candidate |
| P5 | Flip `ignore_default_excludes` default to false (`protocol/src/config_types.rs`) | Default leaks exported env secret VALUES into shell snapshots | — | candidate (controversial default flip) |
| P6 | Config gate for git workspace metadata in turn metadata (repo path/remotes/HEAD/dirty on every request) | Ungated local-repo disclosure per request | — | candidate |
| — | Per-role `model_provider` override for subagents (feature, not privacy) | `AgentRoleOverrides` in `core/src/agent/role.rs` lacks model_provider | #47752, #14039, #26767, #40858 | candidate (feature) |
| — | Tolerant model catalog: accept standard `/v1/models` shape (gateway compat: neuralwatt etc.) | `codex-api/src/endpoint/models.rs` | — | candidate (gateway compat) |

P1+P2+P3 landed 2027-01-01 as `fork-patches/0001..0003` (branch
`patch-batch-1` retained for provenance). Verification: `cargo check` green on
all five affected crates incl. tests (only pre-existing upstream warnings),
statsig bootstrap test passing, and the series `git am`s clean onto pristine
`rust-v0.180.0`.

Next patched release: `scripts/release.sh rust-v0.180.0 1`.