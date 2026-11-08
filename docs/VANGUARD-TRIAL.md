# 锋卫试装

进入游戏按 **5** 换上「锋卫试装」，再按 **5** 恢复试装前的搭配。按 **4** 可轮换整套装甲。试装保留手上的装备、当前能量、动作进度与人物大小。**1 / 2 / 3** 切换装备，**- / +** 调整人物大小，**0** 恢复原尺寸，靠近补给点按 **E** 补能。

新外观用 imagegen 四向素材制作。头盔、躯干、肩甲、手臂与腿脚的颜色和图案按原动作投到四槽遮罩，保持脚底和握点位置。四张独立图集实际用于持枪、行走、单手持物、受击、冲刺和倒地，显示层继续使用 96×96 细节网格。

源图与完整提示词在 [素材目录](../art/protagonist/vanguard/source/)。装备定义为 `resources/armor/vanguard_armor.tres`。需要从源图重建时，在项目根目录用 Godot 运行 `--headless --path . --script res://tools/bake-vanguard.gd`。重新覆盖本试装图集时在命令末尾加 `-- --replace`。四槽换装的接口见 [部件说明](ARMOR-PARTS.md)。

新版程序在 `builds/vanguard-final/ZeroBoundary.exe`，使用 `tools/build-vanguard.ps1` 构建。
