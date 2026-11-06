# Stance Refinement Implementation Plan

> **For agentic workers:** Use superpowers:subagent-driven-development or executing-plans; regression tests first.

**Goal:** Smaller firearms, two-handed pistols, single-handed utility props, continuous locomotion during reload, applied to the real game and uploaded to GitHub.

**Architecture:** Independent locomotion clock supplies lower-body walk frames; action clock still drives upper-body reload. Weapon visual transform supplies scaled grips and item classification without moving gameplay nodes. Retain the current torso compositor and alpha outline.

**Tech Stack:** Godot 4.7.2 / GDScript, Windows PowerShell 5.1.

**Spec:** docs/superpowers/specs/2026-11-07-stance-refinement-design.md

## Constraints and Review Focus

- Preserve Player/Game/Health/world/camera and all original protection checks.
- All weapon visual endpoints share scaling/translation; aiming left/up/down must not invert shoulder lift.
- Reload seek/repeated action calls must not reset walking phase; zero motion, pause/death/reset are separate cases.
- Grenade is a non-firing held prop with explicit UI, not a disguised pistol; firearm ammo/protocols remain continuous.
- Keep bounded caches and lifecycle cleanup, and recheck actual GPU pixels/EXE resources.

### Task 1: Independent locomotion
- [x] Add failing unit and real-main movement/reload regressions.
- [x] Implement separate locomotion texture/clock/face API, preserving action-state contracts.
- [x] Compose lower-body walk frames and correct pose/cache keys; verify pause/death/reset.

### Task 2: Equipment proportions and stance
- [x] Add failing scaled endpoint and two-handed-pistol/single-hand-tool tests.
- [x] Implement 0.65 firearm draw scale, shared grip/muzzle transform, dedicated non-firing grenade selection and HUD.
- [x] Generate/export held grenade PNG, refine rifle/pistol elbows and hand layering using official visual references.

### Task 3: Delivery
- [x] Review and resolve findings; run complete old/new suites and resource audit.
- [x] Capture real-main new-size/profile comparison and moving-reload sequence; build/test new EXE/PCK.
- [x] Update use/evidence docs, copy local artifact, commit/push/update PR and verify remote SHA.
