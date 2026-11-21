# 主角动画包与独立预览

日期：2026-11-06；接入状态更新：2026-11-07。动画包及独立预览现已通过视觉组件接入正式玩家，按F5运行主游戏即可看到；详见 [正式游戏接入说明](PLAYER-ANIMATIONS-IN-GAME.md)。武器规则、碰撞、摄像机及主入口保持原样。

## 内容

44 个不同的48×48透明帧组成三个图集，脚底锚点统一为(24,36)，PNG只使用不透明或全透明像素。方向行次序为向下south、向上north、向左west、向右east；向上是独立绘制的背面。

| 图集 | 尺寸 | 内容 |
| --- | --- | --- |
| `art/protagonist/animations/walk.png` | 192×192 | 四方向，每方向4帧行走，8FPS |
| `art/protagonist/animations/actions.png` | 288×192 | 四方向，每方向6个动作姿势 |
| `art/protagonist/animations/death.png` | 192×48 | 4帧共享侧倒过程，最后一帧保持 |

`frames/` 同时保留每个48×48单帧。播放器构建28个命名动画：七种状态×四方向。待机是稳定站姿，受击是短时关键姿势与反馈，冲刺是前倾关键姿势与拖影；这三种不宣称各有多帧身体循环。射击使用2帧肩部反馈，换弹使用2帧手部变化；倒地复用同一侧倒过程，不含四套独立朝向倒地。

![四方向行走预览](../reports/player-animations/walk-preview.gif)

## Windows 启动

有本地独立构建时，双击 `builds/player-animations/PlayerAnimationPreview.exe`，无需安装Godot。该EXE未纳入Git；朋友clone后使用下方源码入口或自行构建。

在项目根目录的 **Windows PowerShell** 中执行以下命令，将引擎路径改为自己安装的位置：

```powershell
Set-Location -LiteralPath 'C:\Dev\zero-boundary'
& '.\tools\preview-player-animations.ps1' -GodotPath 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe'
```

也可以在Godot导入 `C:\Dev\zero-boundary\project.godot`，打开 `scenes/player_animation_preview.tscn` 后按F6。不要为预览修改项目主入口。预览不依赖M04的337文件历史快照。

操作：WASD移动，鼠标瞄准，左键触发射击反馈，R换弹，空格冲刺，H受击，K倒地，Enter复位，P暂停。面板按钮可切动作和方向。倒地后需复位才能继续；演示只改变动画状态，不结算真实伤害或弹药。

## 使用与制作

`scripts/animation/player_animation.gd` 是可复用的纯视觉节点；内部使用SpriteFrames与AnimatedSprite2D。`set_motion(Vector2)`选择方向和行走；`play_action(state, face)`播放一次动作；`reset_animation()`解除倒地并复位。完整帧次序、帧率及来源见 `art/protagonist/animations/manifest.json`。每帧从相同脚底锚点绘制，枪械、阴影应继续独立。

原始大图与完整提示词保存在 `art/protagonist/animations/source/`，由内置image_gen生成。`tools/export-player-animations.ps1`只做规则裁切、最近邻缩小、固定色板/透明度离散及拼图，不调用付费API。重新导出图集在项目根目录的PowerShell执行：

```powershell
& '.\tools\export-player-animations.ps1'
```

原始生成图不是最终切片，运行时使用三个精确尺寸图集。四方向行走GIF可用Windows PowerShell 5.1及系统WPF编码器重新生成：

```powershell
& 'C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe' -NoProfile -ExecutionPolicy Bypass -File '.\tools\export-player-animation-gif.ps1'
```

## 验证与构建

在项目根目录的PowerShell执行，先设置自己的引擎路径：

```powershell
$GodotPath = 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe'
& $GodotPath --headless --path . --editor --quit-after 120
& $GodotPath --headless --path . --script 'res://tests/test_player_animation.gd'
& $GodotPath --headless --path . --script 'res://tests/test_m04_art.gd'
& '.\tools\verify.ps1' -GodotPath $GodotPath -LogDirectory '.tools\animation-checks\regression'
```

独立预览构建会建立隔离副本，在副本中指定动画场景入口，不改原项目配置。准备对应导出模板后执行：

```powershell
& '.\tools\build-player-animation-preview.ps1' -GodotPath $GodotPath -TemplateDirectory 'C:\Tools\Godot\export_templates\4.7.2.stable' -OutputDirectory 'builds\player-animations'
```

动画包及独立预览阶段的记录见 [2026-11-06交付记录](../reports/player-animations/DELIVERY.md)；正式游戏的状态绑定、受击时机与武器遮挡已完成接入验证，见 [2026-11-07接入记录](../reports/player-integration/DELIVERY.md)。
