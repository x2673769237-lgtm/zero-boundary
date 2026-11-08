# 禁区掠夺者：零界

Windows 单人 2.5D 像素俯视战术射击原型，使用 Godot 标准版与 GDScript。[本仓库](https://github.com/x2673769237-lgtm/zero-boundary)用于受邀朋友私下协作，主分支为 `main`。

当前协作说明更新于 **2026-11-08**。根目录 `README.md` 保留为 M02 历史说明；当前工程入口、阶段边界和协作方法以本页及 [CONTRIBUTING.md](../CONTRIBUTING.md) 为准。

## 当前内容

- **M03 协议基础系统**：主入口仍为 `scenes/main.tscn`；独立协议试验场支持获得、单槽装备和卸载“动能回收”。有效命中积累 3 层，下一次有效命中额外造成 10 点伤害。尚无正式战利品、背包、撤离成长或完整关卡。详见 [M03 交付记录](../reports/m03/DELIVERY.md)。
- **M04.1 独立工程预览**：`scenes/art_preview.tscn` 展示七种箱体规格、排序与透明遮挡对照。它是程序绘制的工程样板，没有真实战斗运行态，也没有接入正式游戏美术。五类计划 PNG 仍为 `planned`。详见 [实施规格](../docs/M04-ART-IMPLEMENTATION.md)。
- **主角静止身体设计母版**：已有透明背景设计 PNG，实际为 **1254×1254**；不是 48×48 游戏切片，未完成动画、锚点对齐或正式接入。详见 [母版验收记录](../art/protagonist/v1/验收记录.md)。
- **正式玩家动画、原始动作持物与枪口弹道**：**1** 为直接使用生成PNG的AR-08「裂隙」未来步枪、**2** 为K-9双手手枪、**3** 为手雷单手持物。单手道具保留原始人物完整动画，只把当前物品放到原画手位，不重画双臂、不随鼠标重新摆臂。枪械继续从真实枪口发射。手雷暂不包含投掷/爆炸。当前位于 `codex/player-animations` 分支和 [PR #1](https://github.com/x2673769237-lgtm/zero-boundary/pull/1)，**尚未合并 main**。详见 [武器说明](../docs/WEAPON-GRIPS.md) 和 [本轮交付记录](../reports/armor-parts/DELIVERY.md)。

- **分层手臂与装甲外观（2026-11-08）**：持枪保留肩甲，按 **4** 在巡行装甲与沙灰装甲之间切换。装备外观贯穿持枪、单手持物和倒地。详见 [装甲接入说明](../docs/ARMOR-APPEARANCES.md)。

- **能量武器与补能（2026-11-08）**：两枪耗空后自动充能，蓝/橙/红分别表示就绪/充能中/耗尽，R不换弹。靠近出生点左上方的能源补给点按 **E**，可重复补满两把枪。

- **四槽装甲部件**：头部、躯干、手臂和腿脚各有透明图集与独立装备接口。未来背包可按槽安装部件。详见 [部件模板与接入说明](../docs/ARMOR-PARTS.md)。

- **细像素与可调体型**：角色采用二倍密度细节渲染。按 **- / +** 调整体型，按 **0** 恢复，枪械和道具一起缩放。见 [像素细节与体型说明](../docs/PLAYER-DETAIL.md)。

- **锋卫试装**：生成的四向外观已做成正式动画图集。按 **5** 试装，再按 **5** 恢复之前的搭配。见 [试装说明](../docs/VANGUARD-TRIAL.md)。

![装甲外观与持枪肩甲](../reports/modular-armor/gpu/urban-equipment.png)

[查看裂隙主武器贴图与正式游戏](../reports/muzzle-rifle/gpu/primary-art-and-game.png)

[查看旧手动武器移动换弹记录](../reports/muzzle-rifle/moving-reload.gif)

[查看原四方向行走预览](../reports/player-animations/walk-preview.gif)

[查看原主角静止设计母版](/art/protagonist/v1/player-idle-design-v1.png)

M03 历史报告记录了 585 项断言通过；M04.1 历史证据见 [该阶段交付报告](../reports/m04.1/DELIVERY.md)。这些数字属于对应日期的历史运行，不能作为本次 clone 或你的设备已经验证通过的证明。

## Windows 获取和启动

先安装 Git，并准备已安装的 Godot 标准版编辑器。既有交付记录使用 `4.7.2.stable.official.ed1daf0bf`；这不是“最新版本”声明，也不保证其他版本兼容。私有仓库须先接受邀请，并使用有权限的 GitHub 账号完成 Git 认证；不要把 token 写进命令或仓库地址。

在 **Windows PowerShell** 执行：

```powershell
New-Item -ItemType Directory -Path 'C:\Dev' -Force | Out-Null
git clone --branch 'codex/player-animations' 'https://github.com/x2673769237-lgtm/zero-boundary.git' 'C:\Dev\zero-boundary'
if ($LASTEXITCODE -ne 0) { throw '克隆失败，请检查仓库权限与 Git 认证。' }
Set-Location -LiteralPath 'C:\Dev\zero-boundary'
git branch --show-current
```

打开已安装的 Godot 编辑器，在项目管理器选择“导入”，选中 `C:\Dev\zero-boundary\project.godot`，等待导入后按 **F5** 运行主项目。主场景不会自动获得或装备协议。

`.tools/`、`.godot/`、`builds/` 不进入 Git，因此 clone **不附带 Godot 编辑器、导出模板、导入缓存或 EXE**。首次导入生成 `.godot/` 是正常行为。

也可在项目根目录的 PowerShell 指定你本机编辑器的完整路径；以下引擎路径请替换为实际位置：

```powershell
Set-Location -LiteralPath 'C:\Dev\zero-boundary'
$GodotPath = 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe'
if (-not (Test-Path -LiteralPath $GodotPath -PathType Leaf)) { throw '请将 GodotPath 改为本机编辑器路径。' }
& $GodotPath --editor --path .
```

`Weapon` 管理两枪独立能量和切换；`Game` 接入能源补给点，原Player/Health控制与场景碰撞保持。

主游戏操作：WASD移动、鼠标瞄准、左键射击、空格冲刺、Esc暂停；**1 / 2 / 3** 分别选择AR-08双手、K-9双手、手雷单手持物，**4**切换装甲外观。两枪耗空后自动充能，AR-08需1.4秒、K-9需1.1秒，R不换弹；切枪有0.12秒准备时间，收起的枪继续充能。靠近出生点左上方(128,432)的补给点按 **E** 可重复补满两枪。手雷仍为展示道具，不包含投掷/爆炸。协议试验与独立美术预览可分别运行：

```powershell
# 在同一 PowerShell 中，关闭上一次运行窗口后分别执行。
& $GodotPath --path . 'res://scenes/protocol_lab.tscn'
# 协议试验：F6 获得、F7 装备、F8 卸载。
& $GodotPath --path . 'res://scenes/art_preview.tscn'
# 美术预览：左右切箱体，1/2/3 切案例，G 切参考线，N 切霓虹示意。
```

在编辑器中也可打开对应场景按 **F6**，无需修改主入口。旧 `preview-m04.ps1`、`verify-m04.ps1` 和 M04 启动器依赖原机器的 **337 文件冻结快照**，其中包含不入 Git 的缓存与旧构建，**不适用于新 clone**。以上直接运行场景的方法不执行该历史快照校验；本次未修订原保护工具。

## 验证与本地构建

以下命令均在 `C:\Dev\zero-boundary` 的 **PowerShell** 中执行，`$GodotPath` 仍指向上面选定的编辑器。新日志放到忽略目录，避免覆盖历史报告：

```powershell
$ErrorActionPreference = 'Stop'
Set-Location -LiteralPath 'C:\Dev\zero-boundary'
$RunStamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$LogDirectory = Join-Path 'C:\Dev\zero-boundary\.tools\local-reports' "verify-$RunStamp"
& '.\tools\verify.ps1' -GodotPath $GodotPath -LogDirectory $LogDirectory
& '.\tools\audit-resources.ps1' -LogDirectory $LogDirectory
```

`verify.ps1` 执行导入、现有 31 套测试及场景启动检查，包含原始持物帧、动画、真实游戏接入与视觉场景保护；遇到引擎错误或警告会失败。请以本次控制台输出和新日志为准；它不等于音效或长时游玩验收。本次没有新增 CI。

构建还需要 `export_presets.cfg` 指定的本地 **4.7.2** Windows 导出模板。下面第一条命令会下载固定版本编辑器与模板到 `.tools/`；若该位置已有匹配文件，可跳过准备步骤：

```powershell
& '.\tools\provision-engine.ps1' -Version '4.7.2'
$BuildGodotPath = 'C:\Dev\zero-boundary\.tools\godot\editor\Godot_v4.7.2-stable_win64_console.exe'
$TemplateDirectory = 'C:\Dev\zero-boundary\.tools\godot\export_templates\4.7.2.stable'
& '.\tools\build-vanguard.ps1' -GodotPath $BuildGodotPath -TemplateDirectory $TemplateDirectory -OutputDirectory 'builds\vanguard-final'
& '.\builds\vanguard-final\ZeroBoundary.exe'
```

最新本地交付为 `builds/vanguard-final/ZeroBoundary.exe`，内嵌 PCK，可单独运行；clone 后须自行构建。`build-vanguard.ps1` 可指定编辑器、导出模板和输出目录，并检查内嵌正式场景中的锋卫外观与试装切换。旧 `builds/muzzle-rifle-final/`、`builds/player-integration-final/`、独立动画预览及 M02/M03 构建保留为历史版本。实际构建记录见 [本轮交付报告](../reports/vanguard/DELIVERY.md)。

## 协作与许可

先阅读 [协作约定](../CONTRIBUTING.md)，从 `main` 建立 `feature/xxx` 或 `art/xxx`，提交后发 PR。保留 Godot 的 `.uid`、资源旁 `.import`；不提交 `.godot/`、`.tools/`、`builds/` 或任何 token。

项目未授予开源许可，不新增 MIT、Apache 等项目许可证。第三方组件声明见 [LICENSES.md](../LICENSES.md)，其中 Godot 的许可不等于本项目代码或美术的开源授权。
