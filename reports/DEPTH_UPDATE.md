# 俯视2.5D更新 v0.2.0

日期：2026-11-03。用户已选择保留俯视方向，增加箱体厚度、立墙、光影和前后遮挡。

## 已完成

- 七个箱体由平面地面绘制拆为独立立体对象：抬高32–42像素的顶面、正立面、右侧面、金属棱边与统一右下投影。
- 厂房增加74段有高度的墙体、墙冠、铜管与冷色灯带，降低地面网格反差，让物体更突出。
- 箱体、角色、弹丸按地面接触点Y统一排序。地面/投影固定在后，准星和HUD在前，枪械继承持有者深度。
- 玩家被箱体遮挡时，箱体平滑淡化至0.48，补充只对玩家显示的辨识轮廓；走到箱前后恢复正常显示。
- 玩家和哨兵增加头盔、肩甲、躯干、腿靴的高度层次及独立脚底影；枪管、弹丸与准星统一抬高8像素显示。

保留：俯视操作、二维物理坐标、七箱布局、碰撞足迹、AStar网格、移动/冲刺数值、弹药/射速/伤害、敌人状态机。弹丸的视觉高度不参与射线计算，原来的扫掠与防穿墙逻辑继续有效。没有改为等距坐标或引入3D物理。

## 验证证据

Godot实测版本：4.7.2.stable.official.ed1daf0bf。当前源码19份GDScript（含4份测试）、3份场景。

| 检查 | 实际结果 |
|---|---|
| 核心与场景回归 | 49 checks / 0 failures |
| 敌人回归 | 28 checks / 0 failures |
| HUD回归 | 81 checks / 0 failures |
| 新增纵深/遮挡/弹道检查 | 24 checks / 0 failures |
| 合计 | **182项断言全部通过** |
| 编辑器无界面扫描/导入 | 最终退出0，日志无Error/Warning |
| 资源引用 | 22份源文件、55条引用、缺失0 |
| 主场景冒烟 | 固定60Hz、1800帧（30秒模拟），退出0且无Error/Warning |
| Release导出 | 实际生成单文件EXE，导出日志无Error/Warning |
| Release EXE启动 | 固定60Hz、1800帧，退出0且无Error/Warning |
| 实际GPU渲染 | NVIDIA RTX3080 / OpenGL Compatibility，1280×720；整体、箱后、箱前截图均已检查 |

新测试不是只验证文件存在：`tests/test_depth.gd`覆盖箱前/箱后排序、遮挡淡化与恢复、轮廓显隐、脚底影、敌人与弹丸深度、箱体四侧射线、视觉外伸不扩大碰撞，以及场景释放。新增组件先执行缺失失败；轮廓两项断言先失败后通过。原始红测试保留在 `reports/depth-red.log`、`reports/depth-outline-red.log`。

独立审查：`reports/depth-review.md`。附加headless验证103/103通过（23项纵深与生命周期、80项多方向瞄准；不并入上述182项主测试统计），覆盖74墙片、同Y取整、父层隔离、死亡深度、显示偏移、失效observer与场景清理。本轮没有确认的P0/P1/P2待修复项。

## 截图

- `reports/depth-overview.png`：新版场景总览。
- `reports/depth-behind.png`：玩家在箱后，箱体淡化并出现玩家轮廓。
- `reports/depth-front.png`：玩家走到箱前，正常前景显示。

图片来自Godot实际GPU帧，由 `tools/capture-depth.gd` 在固定场景状态保存；不是概念图，也不声称这些固定帧截图等同于完整人工通关。捕获脚本没有操作或关闭用户的游戏窗口。

另外已实际打开最终Release EXE，并通过Windows窗口截图确认新版箱体侧面、墙体和角色阴影正常显示；窗口保留供用户游玩。

## 产物与回退

- 新版：`builds/windows/ZeroBoundary.exe`，109,336,832字节。
- SHA256：`D02BE0C04E25A1337547BD3E2547B5AA42933379132BD8760E8EDEF80E95DD06`。
- 旧版EXE：`builds/archive/ZeroBoundary-flat-P0.exe`。
- 旧版分发包：`builds/archive/ZeroBoundary-flat-P0-Windows-x64.zip`。
- 视觉改动前相关源码备份：`.tools/backups/before-depth-pass/`。

未重置仓库、未删除旧资源、未修改其他工程、未自动提交或发布。

## 已知边界

- 本机WASAPI仍报告12声道不受支持；GPU捕获日志原样保留，没有静音或改系统设置来隐藏警告。声音听感尚未验收。
- 遮挡判断使用保守矩形近似，在少量边缘位置会提前数像素淡化或显示轮廓（独立审查P3）；这是可见性余量，尚未做逐像素/投影多边形剪裁。
- 当前是绘制出的2.5D视觉效果，阴影为美术投影；没有新增3D高低差、爬台、真实光线追踪或高度弹道。
- 多设备/DPI、缺中文字体的系统及完整人工清场仍未进行矩阵验收。

复跑：在工程根目录PowerShell执行 `& '.\tools\verify.ps1'`、`& '.\tools\audit-resources.ps1'`。图形截图使用实际Godot运行 `--path . --script res://tools/capture-depth.gd --fixed-fps 60 --resolution 1280x720`。
