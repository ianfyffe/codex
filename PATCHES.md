# Patch series — the product delta

Source of truth for every change this fork makes to upstream codex.
Patches apply in numeric order via `git am` at release time (see
`scripts/release.sh` and `FORK.md`). Each patch is `git format-patch` output;
the commit message must explain what and why, with upstream issue refs where
relevant.

## Landed patches

| # | Patch | Purpose | Upstream ref | Status |
|---|-------|---------|--------------|--------|
| 0001 | P1 — sanitize statsig `target_app` label | Replace anomalous literal with `"codex-cli"` (`core/src/statsig.rs`) | — | SHIP (adversarial review 2027-01-01); unchanged |
| 0002 | P2 — drop ungated announcement-tip fetch | Remove unconditional startup GET to raw.githubusercontent.com; local tips fallback unchanged (`tui/src/lib.rs`, `tui/src/tooltips.rs`) | — | SHIP (adversarial review 2027-01-01); unchanged |
| 0003 | P3 — harden locally created stores | Owner-only permissions for newly created rollouts, runtime SQLite DBs, shell snapshots, attachments | — | **v2 reworked after adversarial review (2027-01-01)**; shipping in `nw.1` |

### P3 v2 — policy and review outcome

v1 chmodded every store on every open and was rejected by adversarial review
(P1 SHIP, P2 SHIP, P3 FIX-BEFORE-SHIP; series HOLD). v1 broke
`required_nfs_migration_preserves_runtime_data_and_backups_after_restart` by
overriding upstream's deliberate permission preservation, left write-then-chmod
race windows on secret-bearing shell snapshots, skipped corruption-recovery
rebuilds, and chmodded app-server-side attachment paths from the TUI host.

v2 policy (fork decision, keeps upstream semantics): **harden only files and
directories this process creates; never modify pre-existing files.**
Upstream's NFS migration prompts before changing permissions and preserves
source modes; this fork must not silently strip group/other bits.

Review findings resolved in v2:

- M1 — NFS-migration test broken / permission preservation overridden → fixed by
  creation-only policy; test passes (265/265 codex-state).
- M2 — corruption-recovery rebuild returned an unchmodded 0644 pool → rebuild
  path now pre-creates and hardens the rebuilt DB.
- M3 — snapshots/attachments written 0644 then chmodded (race + crash window) →
  files created atomically at 0600 (mode at open); dirs 0700 only when newly
  created.
- M4 — upgrade path leaves pre-existing files 0644 → out of scope by policy;
  documented as residual risk below (manual sweep option in HARDENING.md §6).
- M5 — attachment chmod ran on TUI host against app-server-side paths → gated to
  `AppServerRequestHandle::InProcess(_)`; remote/cloud hosts keep their own
  permissions.

### Verification record (toolchain 1.99.1, runs from `codex-rs/`)

Mandatory test environment: **`RUST_MIN_STACK=8388608`** (justfile line 8 and
the upstream CI workflows; libtest's default ~2 MiB stack overflows in deep
debug-build fixtures, aborting the test process) and **`CARGO_INCREMENTAL=0`**
(incremental artifacts grew to 54 GB and filled the disk on 2027-01-01; cleaned).

Results for P3 v2 on `patch-batch-1`:

- `cargo check` (codex-core, codex-tui, codex-rollout, codex-state,
  codex-backend-client, `--tests`): green — only 2 pre-existing warnings
  (`core/src/session/tests.rs` unused imports).
- `cargo test -p codex-state --lib`: **265/265** passed (includes the
  NFS-migration test v1 broke and the new sqlite regression test).
- `cargo test -p codex-rollout --lib`: **194/194** passed (includes the
  0300-dir test and the new rollout regression test).
- `cargo test -p codex-core --lib shell_snapshot`: **26/26** passed.
- `cargo test -p codex-tui --lib`: **7085 passed / 51 failed / 7 ignored**.
  All 51 failures were attributed and none is attributable to the fork patches:
  - **42 snapshot mismatches** — upstream tag-tree artifact: `rust-v0.180.0`
    has `Cargo.toml` version `0.180.0`, while the tag's TUI snapshots expect
    `v0.0.0` (recorded on upstream `main`). Diffs are `0.0.0` → `0.180.0` plus
    consequent width/wrap shifts and two version-dependent service-notice
    cases; no snapshot file was modified by this series.
  - **8 insta "inline snapshot assertions in loops" panics** — plain
    `cargo test` runs multiple tests sharing an inline-snapshot helper in one
    process; each of the 8 passes when run individually. Upstream CI uses
    `cargo nextest` (per-test process); nextest is not installed here.
  - **1 clipboard test**
    (`app::owned_transcript::tests::fullscreen_composer_mouse_copy_and_input_ownership`)
    — environmental on this Wayland desktop: with `WAYLAND_DISPLAY`/`DISPLAY`
    unset it passes; in the desktop session primary-selection detection makes
    selection release publish PRIMARY, leaving the in-memory clipboard busy.

### Residual risks (P3)

- **Pre-existing files keep their mode by policy** — installs upgrading from
  an older build leave existing rollout/SQLite/snapshot files at their old
  permissions. Manual sweep option is documented in HARDENING.md §6.
- **Remote/cloud attachments unhardened** — hardening is gated to in-process
  app-server handles; server-side hosts keep their own permissions.
- **macOS ACLs unaddressed** — only POSIX mode bits are set.
- **Legacy `logs_2.sqlite`** — cleanup paths open it with
  `create_if_missing(false)` and never create it (moot).
- **Historical rollouts predate the patch** — existing rollout files are not
  rewritten; manual sweep per HARDENING.md §6.
- **Compression preserves source permissions** — archives created from
  hardened files keep their mode, but files compressed before the patch retain
  old permissions.
- **Best effort throughout** — chmod/open-mode failures are ignored (read-only
  mounts, NFS, remote filesystems).

## Candidates under evaluation

Ranked after the 2027-01-01 three-lens privacy audit (see
`~/src/codex-hardening/HARDENING.md` for the full trail; all claims verified
against rust-v0.180.0 code):

| # | Patch | Rationale | Upstream ref |
|---|-------|-----------|--------------|
| P4 | Stop TRACE-logging assistant deltas (`tui/src/markdown_stream.rs:77`) and realtime text into fixed-filter logs | Assistant reply text on disk regardless of RUST_LOG; keep event structure, drop content | — |
| P5 | Flip `ignore_default_excludes` default to false (`protocol/src/config_types.rs`) | Default leaks exported env secret VALUES into shell snapshots | — |
| P6 | Config gate for git workspace metadata in turn metadata (repo path/remotes/HEAD/dirty on every request) | Ungated local-repo disclosure per request | — |
| — | Per-role `model_provider` override for subagents (feature, not privacy) | `AgentRoleOverrides` in `core/src/agent/role.rs` lacks model_provider | #47752, #14039, #26767, #40858 |
| — | Tolerant model catalog: accept standard `/v1/models` shape (gateway compat: neuralwatt etc.) | `codex-api/src/endpoint/models.rs` | — |

First patched release: P1+P2+P3 as `fork-patches/0001..0003`, cut with
`scripts/release.sh rust-v0.180.0 1`.
