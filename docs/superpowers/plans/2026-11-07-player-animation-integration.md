# Player Animation Integration Plan

> **For agentic workers:** Use superpowers:subagent-driven-development or superpowers:executing-plans. Implement task-by-task and verify actual behavior.

**Goal:** Apply the existing animation pack to the real game player and deliver a verified Windows game and updated GitHub PR.

**Architecture:** A child visual controller observes the unmodified Player, Health and Weapon. It hides only old root drawing, drives the existing sprite animator and decorates the existing occlusion outline. An explicit scene-only legacy protection exception is validated by reversible removal and the original hash.

**Tech Stack:** Godot/GDScript, PowerShell, existing PNG atlases.

**Spec:** docs/superpowers/specs/2026-11-07-player-animation-integration-design.md

## Constraints and Review Focus

- Original gameplay scripts, physics, world, health, camera and ray origin must remain byte-identical.
- Only successful shot and actual health decrease trigger visuals; canceled reload/clear/death cannot leave actions stuck.
- Parent.ready binding must capture first-shot/first-damage synchronously and work in both main and protocol scenes.
- Death keeps animating after Game disables player physics; tree pause freezes it; restart leaves no signal/node residue.
- Weapon rotation/position remain authoritative; alpha-frame outline follows pose, only appears under original cargo occlusion.

### Task 1: Real player binding

- [x] Write integration tests and observe RED for missing real player visual.
- [x] Add player_visual_controller.gd, player_frame_outline.gd and one scene child; extend animator API only where needed for authoritative phase.
- [x] Verify true movement, shot/reload/damage/dash/death, pause/clear/reset, fallback and cleanup.

### Task 2: Protection and verification

- [x] Accept only exact reversible scene visual injection in the legacy protection test; keep old baseline unchanged.
- [x] Run old regression, animation, M04 and integration tests, resource audit and independent review; resolve findings.
- [x] Capture actual main-game directions/actions, weapon and cargo front/behind rendering.

### Task 3: Deliver

- [x] Build main.tscn as a Windows standalone EXE using original engine/templates in an isolated export copy; smoke actual EXE.
- [x] Update current docs and new delivery report; leave old reports/builds unchanged.
- [x] Commit, push to codex/player-animations, update PR #1 and verify remote SHA.
