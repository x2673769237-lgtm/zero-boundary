# 武器比例与移动换弹修正版交付

日期：2026-11-07。玩家枪械缩至上一版显示尺寸的65%；手枪固定双手，单手改为手雷等道具；边走边换弹时腿部保持独立步频。正式入口仍为 `scenes/main.tscn`，源码交付在 `codex/player-animations` 分支及 [PR #1](https://github.com/x2673769237-lgtm/zero-boundary/pull/1)，尚未合并 `main`。

**1**：AR-08双手抵肩；**2**：K-9双手合握；**3**：手雷单手持物展示。手雷本轮不包含投掷/爆炸，不能开火、装弹或触发枪声/协议攻击，HUD明确显示持物展示。两把枪的弹药、冷却与战斗数值保留，切回不补弹，协议运行态连续。

![正式游戏武器比例与分类](gpu/grip-comparison.png)

## 修正依据

原腿部裁剪了上身当前动作帧，且仅walk/dash被认为正在移动，导致reload覆盖脚步。现在 `PlayerAnimation` 独立保存下身运动方向、步频时钟与walk图采样；上身动作、换弹seek或动作切换不重置步频。合成图与轮廓缓存包含腿图区域，换弹期间也会刷新。停止/顶墙时下身待机，暂停冻结双时钟，死亡恢复完整倒地帧，重置清空步频。

玩家枪械缩放共用于枪身、握点和枪口闪光；武器节点、原瞄准与地面弹道不变，敌人显示比例不改。步枪在肩部收紧肘部，手枪双手前伸于胸前，手套缩到适合新枪械的像素尺寸。

姿势参考核实于2026-11-07：[U.S. Army Marksmanship Unit训练记录](https://www.army.mil/article-amp/71615/usamu_provides_advanced_marksmanship_training_amt)中的肩部/护木接触关系，以及 [USMC MCRP 3-01B](https://www.trngcmd.marines.mil/Portals/207/Docs/TBS/MCRP%203-01B%20Pistol%20Marksmanship.pdf)图4-5的胸前双手握枪外观。PDF官方索引可检索，直读当前返回403；本项目将可核实的外观要点简化到像素角色，不宣称动作捕捉或完整实兵模拟。

![真实移动换弹连续画面](moving-reload.gif)

动图来自真实主场景GPU画面，角色按实际输入移动，未逐帧伪造腿部。6张对齐角色的画面显示多个脚步阶段，换弹剩余时间持续下降；完整接触表在 `gpu/moving-reload-comparison.png`。

## 实际验证

- **21套、1541项断言，0失败**；库存103、持握180、装备视觉75、独立步频83，原动画255及旧保护/协议/AI/HUD等继续通过。导入及三个入口smoke退出0，无ERROR/WARNING。逐套计数见 `test-summary.json`。
- 新步频测试先失败复现，修复后通过：真实移动+装弹、上身seek不重置脚步、换向/停止/暂停/死亡/重置等。两位实现者交叉只读审查了动画、持握和装备生命周期，未发现阻断问题。
- 真实main GPU **146项检查，0失败**，包含11个世界体和6名原敌人。保存20张1280×720截图、三装备对照和6帧移动换弹接触表。实际移动速度约170像素/秒，装弹过程至少出现3种不同靴子图。采集工具临时停敌人AI，产品AI未改。
- 内嵌PCK从构建目录验证 **97项，0失败**：新手雷PNG/配置、两枪缩放与分类、真实主场景移动装弹、停止/暂停与终态。最终EXE实际GPU运行180帧退出0，构建/运行无ERROR/WARNING。14份关键源码/素材与隔离构建源SHA逐项相同，详见 `verification-summary.json`。
- 资源审计59个文件、172处引用，0缺失。相关工具在Windows PowerShell5.1解析通过。GIF经系统解码确认为576×512、6帧。

本轮未修改原Player/Game/Health、主场景/玩家场景、世界、碰撞、摄像机或原遮挡源码，旧保护基线未重录。

## 最终产物

`builds/stance-refinement-final/ZeroBoundary.exe`，**112230080字节**，内嵌全部运行资源，无需Godot。

SHA256：`C6481A6A8BC93210B659385CA93CC4951E60C537E85FF2D3573A195EAB7296E4`。

相同EXE、快速说明、装备对照和移动换弹动图复制到原项目同名构建目录；旧构建不覆盖。引擎版本 `4.7.2.stable.official.ed1daf0bf`，GPU为OpenGL3.3 Compatibility / RTX3080。完整日志保留在本地 `.tools/stance-refinement/`。

手雷贴图位于 `art/weapons/grenade-held.png`（64×16画布、7×9有效范围），由内置image_gen生成，源图与完整提示词在 `art/weapons/source/grenade-source.png` 和 `grenade-prompt.txt`；脚本只做裁边、最近邻映射、调色板量化与二值alpha，见 `asset-validation.json`。运行和重建命令见 [武器说明](../../docs/WEAPON-GRIPS.md)。

本轮未进行跨显卡/设备或长时游玩验收；项目仍为单人原型，没有新增联网、存档和完整关卡。
