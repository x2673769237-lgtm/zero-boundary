# 角色四槽部件

角色现在可以独立装备头部、躯干、手臂和腿脚。肩甲、袖子与手套属于手臂槽，胸背甲与腰带属于躯干槽。按 **4** 仍可切换整套装甲，整套装备会清除单件覆盖。独立换装接口可以接入后续背包界面。

![原图与透明部件](../reports/armor-parts/gpu/part-layers.png)

![正式游戏逐槽替换](../reports/armor-parts/gpu/part-swaps.png)

## 部件贴图与配置

- `art/protagonist/parts/scout/` 按 `head`、`torso`、`arms`、`legs` 放置 15 张透明图集。模板来自原画中各部件的可见像素。被其他部件遮挡的区域要按新设计补画。
- `resources/armor/parts/` 提供四个可加载的示例资源。复制相应 `.tres` 并设置唯一 `part_id`、名称及自己的贴图。
- 每个部件提供 `walk.png`（192×192）、`actions.png`（288×192）和 `death.png`（192×48）。头部、躯干、手臂还需 `aim.png`（192×48）。持枪手臂的 `aim` 图放肩甲，袖子与手套由该部件的材料参数绘制。
- 保持 48×48 帧网格和脚底锚点 `(24,36)`。方向顺序为南、北、西、东。手臂贴图保留原手位，供手雷等道具附着。自定义部件支持更换轮廓，交界处需和相邻部件对齐。

原始图集和分槽归属表仍可重新导出透明模板。在项目根目录运行 Godot 的 `--headless --path . --script res://tools/export-armor-parts.gd`。导出器会校验四张原图的所有可见像素，并保护已经编辑的模板文件。

## 接入背包

角色初始化时注册一次资源，点击装备时调用 `equip_part`。四个槽独立记录，接口成功后可监听 `armor_parts_changed` 刷新界面。

```gdscript
var equipment: Node = player.get_node("VisualController/ArmorEquipment")
var helmet: Resource = load("res://resources/armor/parts/scout_head.tres")
if equipment.register_armor_part(helmet):
    equipment.equip_part("scout_head")
```

也可以用 `equip_armor_part("head", "urban")` 直接借用沙灰整套中的头部。`get_armor_part_id("head")` 查询当前部件，`clear_armor_part("head")` 恢复整套头部。暂停或结算时装备接口返回失败。拆装延续当前动作、步频和武器能量。

## 本地构建

使用 `tools/build-armor-parts.ps1` 导出 `builds/armor-parts-final/ZeroBoundary.exe`。该构建执行实际主场景启动和内嵌包部件测试。游戏内仍使用 **1 / 2 / 3** 切换装备、**4** 切换整套装甲、靠近补给点按 **E** 补充枪械能量。
