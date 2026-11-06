# Weapon Grips and K-9 Implementation Plan

> **For agentic workers:** Use superpowers:subagent-driven-development or superpowers:executing-plans; tests first for behavior changes.

**Goal:** Correct rifle/pistol/one-handed poses in the real game and add a playable K-9 pistol, then deliver an EXE and update GitHub.

**Architecture:** Weapon configuration supplies exact grips and visuals; two independent ammunition states share one protocol runtime. A composited upper-body/arm rig follows aim and recoil while preserving current locomotion/death state. Alpha outlines read the actual composite, not stale unarmed pixels.

**Spec:** docs/superpowers/specs/2026-11-07-weapon-grips-design.md

## Constraints and Review Focus

- Preserve original AR-08 defaults, Player/Game/Health/world/camera and physics rays.
- No duplicate ammo or protocols from equip or alternate grips; cancel reload without terminal cancellation.
- Exact hand targets follow recoil; different motion/aim directions do not leave unarmed arms or floating hands.
- Missing new assets keep a safe fallback; death/clear/pause/restart cannot re-enable weapons.
- Keep the original cancellation callback unique and all previous regression contracts meaningful.

### Task 1: Assets
- [x] Generate original four-direction torso and K-9 bitmap sources; save prompts.
- [x] Export aligned transparent PNGs and inspect small/enlarged views.

### Task 2: Weapons
- [x] RED tests for profiles/equip/ammunition/cooldown/protocol continuity/terminal guards.
- [x] Implement weapon metadata, two-state switching and HUD/input, retaining old behavior.
- [x] GREEN weapon tests and relevant old suites.

### Task 3: Holding rig
- [x] RED tests for distinct grips, aim/recoil alignment, single free hand, composed outline and lifecycle.
- [x] Implement torso/leg composition and pixel arm/hand rig, integrate real controller.
- [x] GREEN new and existing tests; review and resolve findings.

### Task 4: Delivery
- [x] Full verification/resource audit, actual main-game GPU grip comparison and final EXE/PCK checks.
- [x] New usage and evidence docs; preserve old builds/reports.
- [ ] Commit/push and update PR #1, verify remote SHA.
