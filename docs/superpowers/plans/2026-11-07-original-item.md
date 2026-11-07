# Original Item Pose Implementation Plan

> **For agentic workers:** Use tests first for behavior changes; reuse the current isolated feature worktree.

**Goal:** Original character animation plus the currently held item, with no procedural single-handed arms.

**Architecture:** Full original sprite frames for held props, authored per-frame hand sockets, item-only draw transform; preserve firearm compositor and muzzle logic.

**Spec:** docs/superpowers/specs/2026-11-07-original-item-design.md

## Constraints and Review Focus

- Do not redraw the original body or move either original arm in prop mode.
- Item follows the actual hand of each original frame and stays upright in actor space; mouse angle cannot orbit it.
- Preserve firearms, true muzzle collision, independent walk/reload, lifecycle and all protected sources/baseline.
- Hand metadata must be validated and explicitly packed in Windows exports.

### Task 1: Original hand metadata
- [x] Inspect original idle/walk/hit/dash gloves and author exact hand sockets.
- [x] Validate socket alpha/colour and all required frame coverage.

### Task 2: Replace procedural prop pose
- [x] Reproduce old body mismatch, then render complete original frames unchanged.
- [x] Attach only the held item to the original hand, disable added prop hand overlays and remove unused arm solver.
- [x] Replace obsolete procedural tests; verify all original-frame/equipment/firearm/lifecycle contracts.

### Task 3: Delivery
- [x] Include socket metadata in export filters; run full regression and resource audit.
- [x] Review original-vs-held main-game GPU frames and new EXE/PCK.
- [ ] Copy final artifact, update current docs, commit/push/update PR and verify remote SHA.
