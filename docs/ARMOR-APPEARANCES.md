# 持枪手臂与装甲换装

更新日期为 2026-11-08。正式主游戏保留持枪肩甲，手臂拆为上臂袖子、肘部、前臂与手套。肩甲使用当前装甲贴图中的原始像素，覆盖手臂根部，避免袖子盖住肩甲。

按 **4** 在巡行装甲（灰蓝）与沙灰装甲之间切换，左上方显示当前名称。两套是外观示例；本轮没有新增减伤数值、装甲耐久、背包、掉落或存档。暂停、死亡与清场后不能切换，重新部署恢复默认装甲。

换装不会重置移动步频、射击动作、能量/储能、自动充能进度或当前武器。两把正式枪耗空后自动充能，R不换弹；靠近出生点左上方能源补给点按E可重复补满两枪。枪械继续双手持握；单手道具仍使用原始完整人物帧和原手位，仅替换装甲外观。受击、冲刺和倒地沿用同一套装甲，不会突然变回默认配色。

![巡行装甲四向与三种装备](../reports/modular-armor/gpu/scout-equipment.png)

![沙灰装甲四向与三种装备](../reports/modular-armor/gpu/urban-equipment.png)

## 后续接入装备系统

单件换装使用 [四槽部件模板与接口](ARMOR-PARTS.md)。下文的 `ArmorAppearance` 继续用于注册整套装甲。

`scripts/equipment/armor_appearance.gd` 定义外观资源。每件装甲可提供自己的头胸贴图、八个肩甲区域、上臂/前臂/关节/手套材料颜色与调色映射，也可指定新的行走、动作和倒地图集。当前两件使用已有美术，通过不同配色验证换装；无需为每件装甲重写持枪算法。

美术须保持现有48×48帧网格、脚底锚点(24,36)与原手位：头胸192×48，方向从左至右为南、北、西、东；行走192×192，动作288×192，倒地192×48。肩甲区域按南左右、北左右、西远近、东近远排列，使用单帧局部坐标。新图集改变肩甲、胸甲等外形时，要保持手部连接位置；改变动作骨架需要另配逐帧手位数据。

从已有 `.tres` 复制新配置，填写唯一ID与名称，再由背包的“装备”操作调用以下接口。GDScript示例：

```gdscript
var equipment: Node = player.get_node("VisualController/ArmorEquipment")
var appearance: Resource = load("res://resources/armor/my_armor.tres")
if equipment.register_armor(appearance):
    equipment.equip_armor(appearance.armor_id)
```

注册会验证数据并复制为当前角色所有，重复ID或非法数据会返回false。已注册装甲直接调用 `equip_armor(id)`；`armor_changed(id)` 可用于同步装备界面。配置作为外观定义使用，不直接修改装备实例的内部资源；没有指定的图集继续使用原图。每个角色缓存已用外观的图集，重复切换复用缓存。

## 运行与验证

最新独立程序为 `builds/armor-parts-final/ZeroBoundary.exe`。完整测试与截图见 [交付记录](../reports/armor-parts/DELIVERY.md)。源码仍在 [PR #1](https://github.com/x2673769237-lgtm/zero-boundary/pull/1) 的 `codex/player-animations` 分支，尚未合并main。

在项目根目录的Windows PowerShell执行，替换编辑器和导出模板为本机完整路径：

```powershell
Set-Location -LiteralPath 'C:\Dev\zero-boundary'
$GodotPath = 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe'
$TemplateDirectory = 'C:\Tools\Godot\export_templates\4.7.2.stable'
& '.\tools\verify.ps1' -GodotPath $GodotPath -LogDirectory '.tools\local-reports\armor-tests'
& '.\tools\audit-resources.ps1' -LogDirectory '.tools\local-reports\armor-tests'
& '.\tools\build-armor-parts.ps1' -GodotPath $GodotPath -TemplateDirectory $TemplateDirectory -OutputDirectory 'builds\armor-parts-final'
& '.\builds\armor-parts-final\ZeroBoundary.exe'
```
