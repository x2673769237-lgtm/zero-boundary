# 原始动作单手持物交付

日期：2026-11-07。正式 `main.tscn` 的单手道具已改为“原始完整人物动画＋当前物品”。人物身体、双臂和脚步不再重新拼接；物品跟随每帧原有的手位，鼠标转向不改变持物动作。源码位于 `codex/player-animations` 分支及 [PR #1](https://github.com/x2673769237-lgtm/zero-boundary/pull/1)，尚未合并 `main`。

![左：原始动画；右：正式游戏仅添加当前道具](gpu/original-and-item.png)

四方向待机、四帧行走、受击与冲刺共28帧直接使用原始48×48图像，逐帧RGBA完全一致。`resources/animation/original_hand_sockets.json` 的56个主/副手坐标均核对在原图不透明手套或手腕上；物品只附着主手，原副手继续保留原动作。删除了旧单手手臂避让求解和额外手套覆盖，枪械的双手持握继续使用既有合成方式。

四向步行对照：[向下](gpu/walk-south.png)、[向上](gpu/walk-north.png)、[向左](gpu/walk-west.png)、[向右](gpu/walk-east.png)。每张上排为原图，下排为正式游戏持物画面；游戏画面保留原场景与脚底投影。

手位缺失、非法或落在透明像素时恢复原始人物并停止绘制道具，不猜测位置。该问题先通过GPU像素对照复现，再验证修复：缺少手位时的画面与完全隐藏武器的画面一致。有效数据恢复后道具重新显示，枪械不受影响。

## 实际验证

- 完整25套测试、17667项断言，0失败，导入及三个场景启动检查退出0，无ERROR/WARNING。原始动作套件324项；64角度×4朝向×待机/4帧行走×2父节点变换套件15362项。详细计数见 [test-summary.json](test-summary.json)。
- 真实主场景GPU检查251项，0失败；场景仍保留6个敌人、11个世界体。画面采集只在工具中停用敌人AI并固定采样帧，产品控制未改。
- 最终EXE内嵌PCK检查244项，0失败，确认手位JSON实际打包并从包内主场景加载。独立EXE通过180帧GPU启动验证；导入、导出和运行无ERROR/WARNING。
- 25份关键源码、配置和素材与隔离构建源SHA256一致；资源审计64个文件、195处引用，0缺失。详细证据见 [verification-summary.json](verification-summary.json)。

原始动画PNG、Player/Game/Health、场景、世界碰撞、摄像机和旧保护基线均未改。步枪/双手手枪、移动换弹步频和真实枪口弹道回归继续通过。旧单手程序手臂测试按新要求替换为原图一致性测试，旧报告保留为历史记录。

## 可运行产物

最新程序：`builds/original-item-final/ZeroBoundary.exe`，112242832字节，内嵌运行资源，无需Godot。

SHA256：`3211AD9839D66110BB7608EDB9E0790693A378C133561E34AFD5E495E7C17300`。

同字节EXE、快速操作说明和5张对照图已复制到原项目的同名新目录。旧构建保留。引擎为 `4.7.2.stable.official.ed1daf0bf`，本机验收GPU为OpenGL 3.3 Compatibility / RTX 3080。

按1选择裂隙步枪、2选择双手手枪、3选择手雷持物；WASD移动、鼠标瞄准、左键射击、R换弹、Space冲刺、Esc暂停。手雷仍为持物展示，没有投掷或爆炸玩法。

重建使用 `tools/build-original-item.ps1`；完整Windows步骤见 [武器说明](../../docs/WEAPON-GRIPS.md)。源码、手位数据和对照图进入GitHub；EXE、引擎、缓存及日志保留在本地忽略目录。未进行长时或跨设备兼容验收。
