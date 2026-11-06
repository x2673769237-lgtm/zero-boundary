# 零界 P0 实施计划

> **For agentic workers:** 使用 superpowers:subagent-driven-development 或 executing-plans，按下面的边界并行实现、集成和审查。

**Goal:** 创建并验证可玩的 Windows 原生 Godot P0 战斗原型。
**Architecture:** 独立角色场景、共享 Health / WeaponState、射线扫掠弹丸、Arena 静态碰撞与网格寻路、Game 本局状态、HUD 展示。
**Tech Stack:** Godot 4.7.2 standard、GDScript、PowerShell，无插件。
**Spec:** docs/superpowers/specs/2026-11-03-zero-boundary-design.md

## Global Constraints

- 当前为空仓库，无已有代码可覆盖；在当前目录创建，不操作其他工程。
- Windows / 简体中文 / Godot 原生 GDScript / 无第三方插件。
- 只实现五项 P0；无存档、Steam、成长或协议系统。
- 碰撞层：World=1，Player=2，Enemy=4；弹丸只查询World与对方。
- 无危险重置或清理，不自动提交或发布。

## Review Focus

- 死亡当帧禁用移动、射击与换弹，死亡信号仅一次。
- 重载清除弹丸、暂停、敌人及武器运行状态。
- 高速弹丸不穿墙、一次命中仅一次伤害。
- 敌人失去视线不能隔墙射击，路径避开实体障碍。
- 暂停和失焦不导致输入残留，HUD与本局数据一致。

## Task 1：核心战斗与根场景（root）

Files: project.godot、scenes/main.tscn、scenes/player.tscn、scripts/core/health.gd、scripts/combat/*、scripts/actors/player.gd、scripts/game.gd、tests/run_tests.gd。

Interfaces: Health Node拥有 current/max_health/dead、damage(float)->bool、reset()、changed(current,max)、died()；Player CharacterBody2D拥有health:Node、weapon:Node2D、take_damage(float)、is_alive()->bool，组player；WeaponState RefCounted支持try_fire、start_reload、tick、cancel。

- [x] 写核心测试，先复现缺少实现的失败；实现 Health 与 WeaponState，再验证边界。
- [x] 玩家移动、冲刺、瞄准、武器与 Projectile（Node2D，configure(origin,direction,damage,speed,mask,excluded:Array[RID]))。
- [x] 集成 Game：Arena.setup()、Player、6个Enemy、HUD.bind(player,game)，暂停/重试。
- [x] 扫掠碰撞、死亡、输入与重载回归测试；导入与主场景运行。

## Task 2：厂房和敌人（独立 agent）

Files: scripts/world/arena.gd、scripts/actors/enemy.gd、scenes/enemy.tscn、tests/test_enemy.gd。

Interfaces: Arena Node2D.setup()生成world组静态物体，player_spawn:Vector2、enemy_spawns:Array[Vector2]；find_path(from:Vector2,to:Vector2)->PackedVector2Array（避免覆盖Node.get_path）。Enemy CharacterBody2D.configure(player:Node2D,arena:Node2D)，health共享Health；take_damage(amount:float)、is_alive()->bool；signal eliminated；敌弹使用共享Projectile配置。

- [x] 建立避障与AI死亡/视线的测试或复现，先确认失败，再实现。
- [x] 原创厂房地面、边界、货箱、管道、照明、区域标识；不引外部资源。
- [x] 巡逻、发现、追击、攻击、搜索、返回与死亡，射击前实时视线检测。
- [x] 跑模块测试，向root报告结果，不改root所有文件。

## Task 3：HUD（独立 agent）

Files: scripts/ui/hud.gd。
Interface: CanvasLayer.bind(player:Node,game:Node)；Game拥有remaining:int、elapsed:float、status:String（active/dead/cleared）、restart()、toggle_pause()、quit_game()；Player health.current/max_health，weapon.state.ammo/reserve/reloading/reload_remaining，weapon.config.magazine_size，dash_cooldown_remaining。

- [x] 清晰中文HUD、生命/弹药/冲刺冷却、敌人数、简短操作说明。
- [x] 暂停/死亡/清场面板按钮，鼠标可用，暂停期间按钮可处理。
- [x] 阅读接口并验证挂载，按钮使用信号或调用给定Game入口。

## Task 4：环境与交付（独立 agent + root）

- [x] 官方下载编辑器及模板，核实版本与哈希，不污染其他工程。
- [x] 执行导入、模块与集成测试，实际图形交互，修复发现的问题。
- [x] 新鲜独立审查；打包Windows EXE并运行验证，写中文README和真实审计报告。
