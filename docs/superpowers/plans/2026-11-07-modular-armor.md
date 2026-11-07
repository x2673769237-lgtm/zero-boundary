# Modular Armor Implementation Plan

**Goal:** Retain shoulder armor during weapon animations and provide replaceable armor appearances.

**Architecture:** A resource owns visual materials and shoulder regions; an equipment component applies atlas variants without resetting animation; the existing compositor separates sleeves, forearms and shoulder plates. Protected gameplay sources stay unchanged.

**Tech Stack:** Godot 4 / GDScript / Windows PowerShell.

**Spec:** docs/superpowers/specs/2026-11-07-modular-armor-design.md

- [x] Reproduce shoulder pixel loss and implement layered articulated firearm arms with current armor shoulder pieces.
- [x] Add validated appearance resources, default and alternate palettes, equipment API and game input/HUD integration.
- [x] Verify original-item frames, equip lifecycle, cache bounds, arm layering, exact grips and independent reload walking.
- [x] Capture actual main GPU views of both armors and all equipment, and review them visually.
- [x] Run full regression/resource audit; build and verify standalone EXE and embedded PCK.
- [ ] Update current docs and delivery evidence, copy new build, commit/push and verify GitHub PR head.
