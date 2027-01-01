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

- **Per-role `model_provider` override for subagents** — plumbing
  `model_provider` through `AgentRoleOverrides` (`codex-rs/core/src/agent/role.rs`)
  so `.codex/agents/<role>.toml` can send a subagent to a different provider
  while the parent orchestrates on another. Upstream: #47752, #14039, #26767,
  bug #40858 (overrides silently ignored).
- **Tolerant model catalog** — accept the standard `/v1/models` shape
  (`{"data":[{"id":…}]}`) in addition to the Codex-native catalog format in
  `codex-api/src/endpoint/models.rs`, so gateways (neuralwatt, LiteLLM) can
  feed model discovery and `spawn_agent` validation.