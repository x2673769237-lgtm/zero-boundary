# 持握用四方向上身

`torso.png` 为 192×48 透明图集，四个 48×48 单元依次朝南、北、西、东。它只包含无臂头胸，正式游戏由 `PlayerHoldPose` 合成原动画腿部与像素手臂，脚底坐标不变。

原始生成图、右向修正版和完整提示词保存在 `source/`。运行 `tools/export-weapon-grip-assets.ps1` 只做裁边、最近邻缩放、对齐和固定调色板量化；没有依靠缩放生成动作。运行素材 alpha 只有 0/255，尺寸及 SHA256 见 `reports/weapon-grips/asset-validation.json`。

新 K-9 手枪的原始生成图在 `art/weapons/source/k9-source.png`，提示词同时记录在本目录 `source/prompts.json`。正式武器贴图为 64×16，绘制轴点 `(8,8)`，主握点 `(3,3)`、副握点 `(4,4)` 均相对轴点，完整配置见 `resources/weapons/k9_pulse_pistol.tres`。
