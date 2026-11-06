# Muzzle Rifle Implementation Plan

> **For agentic workers:** Use subagent-driven-development or executing-plans; tests first for behavior changes.

**Goal:** True single-hand utility poses at every angle, a faithful futuristic primary sprite, and real muzzle-origin projectiles in the main game.

**Architecture:** Shoulder-relative free-arm path and proper overlay ownership; player-only primary texture resource with calibrated endpoints; shared gun/muzzle transform, prefix collision sweep and explicit projectile rendering offset.

**Spec:** docs/superpowers/specs/2026-11-07-muzzle-rifle-design.md

## Constraints and Review Focus

- Preserve independent walking/reload clocks, two-handed pistols, item non-firing guard and all lifecycle/protocol contracts.
- Off-hand forearm/glove must stay clear of transformed item alpha, including rear diagonal views and walking.
- The actual held primary uses the same PNG shown in the design; do not substitute procedural blocks.
- Recoil, scale, aiming and muzzle flash share the projectile origin; diagonal and transformed-parent cases matter.
- Body-to-muzzle walls/targets resolve once before any beyond-wall drawing; keep old enemy/direct-projectile defaults.
- Original protected Player/Game/Health/world/camera files and baseline stay untouched.

### Task 1: Single-hand angles
- [x] Reproduce free-arm contact/crossing with failing angle/alpha tests.
- [x] Implement stable outward free-arm path and primary-only item glove overlay.
- [x] Verify unit regressions and actual main all-angle contact sheet.

### Task 2: Primary art
- [x] Generate original transparent future rifle, retain source and prompts.
- [x] Export native compact PNG, calibrate opaque grips/barrel tip and bind player resource.
- [x] Verify actual game uses the identical sprite at correct dimensions.

### Task 3: Muzzle ballistics
- [x] Add failing true-muzzle/recoil/aim/wall-prefix and legacy-default regressions.
- [x] Implement actual muzzle spawn/render/flash/impact coordinates and pre-muzzle blocking.
- [x] Update only obsolete center-origin expectations; keep old protective collision tests meaningful.

### Task 4: Delivery
- [x] Cross-review, full old/new regression, resource audit and real main GPU evidence.
- [x] New EXE/PCK verification and original-project artifact copy; update current use/evidence docs.
- [ ] Commit/push/update PR and verify private remote SHA.
