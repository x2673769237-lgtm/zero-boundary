# 俯视2.5D实施计划

**Goal:** 保留俯视战斗，增加可读的高度、阴影与前后遮挡。
**Spec:** docs/superpowers/specs/2026-11-03-depth-pass-design.md
**Architecture:** 共用Depth静态函数；Arena独立Cargo视觉；既有二维物理保持；角色和弹丸适配手部视觉偏移。

## Global Constraints
- 不改变碰撞足迹、AStar网格、弹丸射线、玩法数值与既有状态机。
- Godot原生GDScript和绘制，无第三方插件或素材依赖。
- 原工程所有文件为用户当前未提交工作，先保留相关文件及EXE副本，不重置或清理。
- 同一Y深度算法，fixed地面/投影在后，准星/HUD在前；武器继承持有者深度。

## Review Focus
- 玩家由箱后走到箱前，顺序正确且不会被完全藏住。
- 玩家/敌人/弹丸不再互相使用固定z=0/12/10而失去深度关系。
- 弹丸视觉抬高后与枪口对齐，实际射线仍被薄墙/箱体挡住。
- 箱体和立墙的视觉底座与碰撞一致，画面显示高度不扩大物理阻挡。
- 截图、完整回归、导出实际验证分别记录，不用结构断言代替视觉验收。

## Tasks
- [x] root：新增tests/test_depth.gd，观察缺少实现失败；新增scripts/visual/depth.gd静态API：at_y(y:float)->int、apply(node:Node2D,ground_y:float)->void，BASE=-2048，地面=-3000，投影=-2990，准星保持100。
- [x] world agent：修改Arena，新增scripts/world/cargo_visual.gd；Arena.cargo_visuals:Array[Node2D]，每箱节点global_position=Vector2(footprint.get_center().x,footprint.end.y)，公开footprint:Rect2/height:float、roof_rect()->Rect2（世界坐标）、set_observer(player:Node2D)->void、occlusion_alpha:float。底层投影由Arena画，箱体独立深度；按玩家实际视觉区域遮挡淡化，离开恢复。地面/墙视觉可更新，不动碰撞与寻路。
- [x] actor agent：修改Player/Enemy绘制及深度、武器与Projectile视觉。Depth.apply在_ready及每次移动之后调用；Weapon位置(0,-8)，弹丸绘制使用世界偏移(0,-8)，先将local绘制旋转抵消后再偏移，物理数据不变。只改上述4文件及新增ActorShadow脚本（如需要）。
- [x] root：Game为cargo绑定player；深度/遮挡/箱体四侧射线和移动回归，实际GPU截图核对。
- [x] root + reviewer：完整回归、新鲜只读审查、修复问题、更新README/报告和Windows EXE及ZIP，保留旧EXE。
