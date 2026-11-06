# 2.5D 视觉改造独立审查

审查日期：2026-11-03。结论：未发现需阻断本次交付的 P0/P1/P2 问题；发现一个低影响 P3 边缘误判，见下文。未修改生产代码、未开启 GUI。

## 发现

**[P3] 遮挡包围盒在角色尚未被遮挡时，会提前几像素触发箱体透明和玩家轮廓。** 位置：`scripts/world/cargo_visual.gd:37-38`，轮廓使用相同判定的位置为 `scripts/visual/occlusion_outline.gd:16`。

第一只箱体的实体足迹为 `(352,256)..(480,416)`，顶面为 `(346,224)..(474,384)`。将玩家放在 `(416,217)`、枪口朝东时，身体下缘即使按步态最大伸展也不超过 y=221，尚未与顶面 y=224 重叠，但 `occludes_actor()` 已返回 true。放在 `(495,230)` 时，身体最左 x=482，已在箱体最右 x=480 之外，同样返回 true。原因是身体判定采用宽32、高42的保守矩形，并将顶面与实体足迹合并成更大的轴对齐矩形。实际影响仅为边缘提前淡化/出现轮廓，没有改变碰撞和射线；不影响本次交付。最小建议：后续将矩形收紧至玩家实际身体包围范围，或在粗判后补投影多边形相交判断。

## 已核对的关键项

- 与 `.tools/backups/before-depth-pass` 比对：箱体/边界的碰撞足迹、AStar 网格与路径逻辑、角色移动和冲刺参数、敌人状态机/射击条件、子弹完整位移射线与伤害参数保持原值。武器朝向现从持有者原点计算，等于改造前 Weapon 无位移时的朝向。
- 箱体、角色、弹丸均用 `Depth.apply()` 的绝对 z；Arena 固定 -3000 不会把箱体重复下移，脚底影保持 -2990。武器保留相对 z=0，继承玩家所在层。74 个墙片均按自身足迹南缘排序。
- `roundi` 的同层范围是半像素：例如 415.49 仍在 y=416 箱体后，415.51 则进入同一层；当前像素取整设计存在这一亚像素近似，未发现整像素的层级反转。尸体停在最后脚底原点，停止物理移动后保留该深度。
- 枪与弹丸、准星统一采用 `(0,-8)` 显示位移；16 个方向验证枪轴、显示准星与弹丸共线。弹丸本地位移先抵消旋转，因此实际显示高度始终为世界向上 8px。物理起点和射线不随显示偏移改变。
- 玩家轮廓仅绑定该玩家；绝对 z=80 位于箱体前、准星100后；死后隐藏。Cargo 观察者释放后不会继续访问失效节点，恢复不透明；整局释放清除全部角色、子弹和附属视觉。
- 目视检查已有实际 GPU 截图 `reports/depth-overview.png`、`reports/depth-behind.png`、`reports/depth-front.png`：箱体有厚度与投影，箱后有轮廓，箱前正常在前。截图由主执行者采集，本次审查未另外启动图形窗口。

## 独立验证

在项目根目录 `C:\Users\Administrator\Documents\ChatGPT\禁区掠夺者：道徒` 的 PowerShell 中运行：

```powershell
& '.tools/godot/editor/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script '.tools/review-depth/review.gd'
& '.tools/godot/editor/Godot_v4.7.2-stable_win64_console.exe' --headless --path . --script '.tools/review-depth/aim_probe.gd'
```

实际结果：纵深与生命周期 **23 checks, 0 failures**；16方向瞄准 **80 checks, 0 failures**。日志为 `.tools/review-depth/review.log` 与 `.tools/review-depth/aim_probe.log`。这103项为审查补充验证，独立于生产测试，不用于替代主执行者的完整回归、GPU截图和EXE导出验证。
