# Player Animations Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development or superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Deliver aligned pixel sprites, a working independent Godot animation preview and GitHub PR.

**Architecture:** Generated source images are mechanically exported to three transparent 48px-cell atlases. A visual-only player builds named SpriteFrames from a JSON manifest; the independent scene demonstrates facing and action state without changing original gameplay.

**Tech Stack:** Godot/GDScript, PowerShell/.NET raster export, built-in image generation.

**Spec:** docs/superpowers/specs/2026-11-06-player-animations-design.md

## Global Constraints

- 48×48 cells, anchor(24,36), south/north/west/east row order, nearest sampling, independent weapon/shadow.
- Keep existing protected files and historical reports byte-identical. New work stays on codex/player-animations.
- States: idle, walk, shoot, reload, hit, dash, death. Death locks and holds last frame until reset.
- No time-driven gameplay changes or damage logic. Invalid state/face/delta safely rejected.

## Review Focus

- Continuous walk/facing switches must not restart animation every frame.
- Death, reload, hit and dash priority and reset must behave predictably.
- Invalid/NaN elapsed time must not corrupt frame position.
- All atlas cells must be nonempty, within bounds and genuinely differ for walk/death.
- New preview must pause and release cleanly and must not mutate old input/game config.

### Task 1: Source art and exact pixel export

- [x] Generate 4×4 walk, 6×4 action and 4×1 death sheets using the existing identity reference.
- [x] Export exact transparent atlases, metadata and prompt/source provenance; inspect 1x and enlarged output.

### Task 2: Animator and interactive preview

- [x] Write tests first for missing resources, frame definitions, facing, progress continuity, priority, pause, death/reset and cleanup; record RED.
- [x] Implement scripts/animation/player_animation.gd and scripts/animation/player_animation_preview.gd, scenes/player_animation_preview.tscn.
- [x] Run tests, then capture actual GPU scene and create a shareable GIF preview.

### Task 3: Verify and upload

- [x] Run base regression and new animation tests; audit resources and protected-file hashes.
- [x] Update the current collaboration README with preview entry and actual limitations; add focused delivery notes.
- [x] Review whole branch, resolve actionable findings, commit and push, create GitHub PR, verify remote SHA.
