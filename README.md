# 禁区掠夺者：零界

**M02 战斗完善版**：最新产物位于 `builds/M02/windows/ZeroBoundary.exe`；上一版 `builds/windows/ZeroBoundary.exe` 保留。M02修复卡顿冷却、弹丸寿命末段和换弹条配置显示，补充轻微枪械后坐、短时撞击和音频配置接口。Camera2D、输入/移动、视口、像素渲染及既有2.5D视觉基线均保持原样。完整报告见 `reports/m02/M02_REPORT.md`。

Windows 单人 2.5D 像素俯视战术射击 **P0 原型 v0.2.0**。保留俯视操作，箱体增加顶面、侧面和厚度，立墙与投影表现高度，角色按地面位置进行前后遮挡。当前目录最初为空，按用户授权新建。

玩家走到箱体后方时，遮挡箱体会淡化并显示玩家轮廓；绕到箱前恢复正常显示。碰撞足迹、寻路、射速、伤害与原操作保持一致。原平面版EXE保留在 `builds/archive/ZeroBoundary-flat-P0.exe`。

## 直接游玩

在工程目录打开 `builds/M02/windows/ZeroBoundary.exe`；若拿到独立分发包，直接打开包内的 `ZeroBoundary.exe`。EXE 内嵌游戏资源，无需安装 Godot；同目录的说明与许可文件可一并保留。目标是清除厂房内的6名机械哨兵，死亡或清场后点击“重新部署”开始新局。

| 操作 | 按键 |
|---|---|
| 八方向移动 | WASD |
| 瞄准 | 鼠标 |
| 全自动射击 | 按住鼠标左键 |
| 换弹 | R |
| 战术冲刺 | 空格；无移动输入时沿上一次移动方向 |
| 暂停 / 恢复 | Esc |

生命100；步枪30发弹匣、120发备弹、每秒8发、每发25伤害、换弹1.4秒。冲刺不是无敌技能，不能穿越墙或货箱。弹药有限，不自动补充；需要重开时按Esc后重新部署。失去窗口焦点会自动暂停。

## 工程与运行

验证引擎：`4.7.2.stable.official.ed1daf0bf` 标准版，GDScript，Compatibility 渲染，无插件。主场景为 `scenes/main.tscn`。默认1280×720窗口、960×540逻辑画面，支持调整窗口；像素图形全部由代码原创绘制。

在 **PowerShell** 中运行以下命令（工程完整路径如下）：

```powershell
Set-Location -LiteralPath 'C:\Users\Administrator\Documents\ChatGPT\禁区掠夺者：道徒'
& '.\.tools\godot\editor\Godot_v4.7.2-stable_win64.exe' --editor --path .
```

重新获取官方编辑器和Windows模板、执行全部验证、导出Windows：

```powershell
Set-Location -LiteralPath 'C:\Users\Administrator\Documents\ChatGPT\禁区掠夺者：道徒'
& '.\tools\provision-engine.ps1'
& '.\tools\verify.ps1'
& '.\tools\audit-resources.ps1'
& '.\tools\build-windows.ps1' -OutputDirectory 'builds\M02\windows' -LogDirectory 'reports\m02'
```

`.tools`、`.godot`、`builds` 不纳入Git；脚本不会修改其他工程或系统设置。引擎与模板来自 Godot 官方下载链接，来源、版本与本地哈希见 `.tools/godot/provisioning.json`。

M02使用现有 `WeaponConfig` Resource：`fire_rate`换算射击间隔（默认8发/秒，即0.125秒），`damage`、`magazine_size`、`starting_reserve`、`reload_duration`、`projectile_speed`、`projectile_lifetime` 可配置。默认寿命1.8秒；`fire_sound`为空时保留原合成枪声；`hit_sound`/`wall_hit_sound`为空时不新增命中声音。射击/撞击音频按短音效使用，最长2秒，结算停止射击声音。`recoil_pixels`默认2像素，设0可关闭；只改变武器绘制，不移动玩家、枪节点或摄像机。

## 文件职责

- `scripts/core/health.gd`：伤害、生命和一次性死亡事件。
- `scripts/combat/`：资源配置、运行时弹药/换弹/射速、扫掠弹丸、武器视觉和合成音效。
- `scripts/actors/`：玩家控制、机械哨兵状态机。
- `scripts/world/arena.gd`：工业厂房、静态碰撞与AStar网格。
- `scripts/game.gd`：本局状态、清场/死亡、暂停、重试。
- `scripts/ui/`：中文HUD、结算面板和准星。
- `scripts/visual/`：统一Y深度、脚底影和玩家遮挡轮廓；`scripts/world/cargo_visual.gd` 为箱体立体绘制。
- `tests/`：核心与场景、敌人、HUD测试，直接由Godot运行。
- `reports/DEPTH_UPDATE.md`：v0.2.0立体效果更新与验证；`reports/AUDIT_REPORT.md`、`reports/review.md` 保留初版审计，`reports/depth-review.md` 为本轮独立审查。

## 当前边界

这是一间厂房的战斗原型，尚无协议掠夺、战利品、撤离成长、存档、完整关卡或Steam集成。没有存档可破坏，也没有旧飞剑/道印资源可迁移。中文通过系统字体回退，当前Windows环境实图显示正常，尚未验证未安装中文字体的系统。

当前设备的WASAPI驱动报告“Unsupported number of channels: 12”。图形和战斗仍可运行；未更改声卡或静音来隐藏警告，音效听感尚未人工验收。首轮Godot `--import` 自动退出时出现过编辑器退出警告，验证脚本改用正常编辑器初始化并等待120帧退出，原始诊断保留在报告目录。

软件包为未签名的开发原型，未进行Steam发行验收。第三方许可见 `LICENSES.md`。
