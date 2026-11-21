# 持握用四方向上身

`torso.png` 为 192×48 透明图集，四个 48×48 单元依次朝南、北、西、东。它只包含无臂头胸，供正式游戏的枪械模式使用；`PlayerHoldPose` 为枪械合成原动画腿部与像素手臂，脚底坐标不变。

单手道具不使用该头胸合成。它直接保留原始48×48完整人物动画，只在原图手位添加当前物品，不重画双臂、不补绘手套，也不随鼠标重新摆臂。四向待机、行走、受击与冲刺共28帧的手位见 `resources/animation/original_hand_sockets.json`；死亡沿用原动画并隐藏道具。最新实装对照见 [原始动作与持物画面](../../../reports/original-item/gpu/original-and-item.png)。

原始生成图、右向修正版和完整提示词保存在 `source/`。运行 `tools/export-weapon-grip-assets.ps1` 只做裁边、最近邻缩放、对齐和固定调色板量化；没有依靠缩放生成动作。运行素材 alpha 只有 0/255，尺寸及 SHA256 见 `reports/weapon-grips/asset-validation.json`。

新 K-9 手枪的原始生成图在 `art/weapons/source/k9-source.png`，提示词同时记录在本目录 `source/prompts.json`。正式武器贴图为 64×16，绘制轴点 `(8,8)`，主握点 `(3,3)`、副握点 `(4,4)` 均相对轴点，完整配置见 `resources/weapons/k9_pulse_pistol.tres`。

K-9绘制比例0.65；当前AR-08「裂隙」使用 `art/weapons/ar08-rift-rifle.png` 的原生24×9枪体、比例1.0，握点和真实枪口由同一变换映射。其源图/提示词为 `art/weapons/source/ar08-rift-source.png`、`ar08-rift-prompt.txt`，`tools/export-rift-rifle.ps1` 可复现机械导出。单手手雷 `art/weapons/grenade-held.png` 为64×16画布、7×9有效范围，贴图保持原始朝向并跟随当前帧的原手位。手雷目前只展示持物，不包含投掷/爆炸。
