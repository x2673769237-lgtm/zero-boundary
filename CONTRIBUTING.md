# 私有协作约定

仓库：[x2673769237-lgtm/zero-boundary](https://github.com/x2673769237-lgtm/zero-boundary)，主分支 `main`。面向受邀朋友协作，未授予项目开源许可。先按 [当前启动说明](.github/README.md) 克隆、导入并确认自己能运行工程；本文所有项目目录示例均为 `C:\Dev\zero-boundary`。

## 开始一项改动

开始编辑前，先约定负责的功能和文件，尤其避免两个人同时修改同一个 `.tscn`、`.tres`、`project.godot` 或美术源文件。场景与资源尽量通过 Godot 编辑器修改；不要为了处理冲突删除 UID 或重新生成整套资源。

在 **Windows PowerShell** 执行，先确认没有需要保存的未提交改动，再同步并创建自己的分支：

```powershell
Set-Location -LiteralPath 'C:\Dev\zero-boundary'
git status --short
git switch main
git pull --ff-only origin main
git switch -c feature/protocol-feedback
```

美术任务将最后一条改为 `git switch -c art/player-idle`；分支名使用实际任务名。若 `pull --ff-only` 失败，先检查分支分叉或本地改动并协调解决，不用强推、重置或清理命令硬覆盖。继续已有远端协作分支时，切到该分支后先执行 `git pull --ff-only`，再开始编辑。

## 文件与阶段边界

- 提交源码、场景、资源定义、实际需要的素材，以及 Godot 生成的 `.gd.uid`、资源旁 `.import` 等标识/导入配置。`.godot/imported/` 是生成缓存，不属于这些旁车文件。
- 不提交 `.godot/`、`.tools/`、`builds/`、本地临时文件、密码、token、认证 URL、私钥或个人配置。检查截图、日志与配置中是否包含凭据；不要将 token 写入 Git 命令。
- `.gitattributes` 保留原始行尾；编辑既有文件时沿用该文件的 CRLF/LF 和编码，避免编辑器整文件转换。部分历史保护测试按 SHA256 比较字节，不要重录哈希来掩盖差异。
- `README.md` 和 `reports/` 中既有交付记录是历史证据。日常验证日志写入 `.tools/local-reports/`；需要新的阶段结论时新增记录，不覆盖旧结论。
- M04.1 环境仍为独立程序美术预览；2026-11-07已把主角48×48动画包通过VisualController接入正式玩家。原1254×1254 PNG仍是设计母版。主角动画修改优先通过视觉组件和图集完成，保持输入、碰撞、伤害、摄像机与弹道契约；玩家场景的受控视觉例外须经可逆剥离校验，不能重录旧哈希。详见[正式接入说明](docs/PLAYER-ANIMATIONS-IN-GAME.md)。

## 本地验证

在项目根目录的 **PowerShell** 中执行；`$GodotPath` 改为你本机已安装的编辑器完整路径。既有交付使用 4.7.2 标准版，其他版本需另行核对兼容性。

```powershell
Set-Location -LiteralPath 'C:\Dev\zero-boundary'
$ErrorActionPreference = 'Stop'
$GodotPath = 'C:\Tools\Godot\Godot_v4.7.2-stable_win64_console.exe'
$LogDirectory = Join-Path 'C:\Dev\zero-boundary\.tools\local-reports' ('verify-' + (Get-Date -Format 'yyyyMMdd-HHmmss'))
& '.\tools\verify.ps1' -GodotPath $GodotPath -LogDirectory $LogDirectory
& '.\tools\audit-resources.ps1' -LogDirectory $LogDirectory
git diff --check
```

玩法变更应同时运行主游戏和相关场景，按改动范围检查实际输入、画面及重新开始。美术 PR 附预览截图，并说明画布、锚点和导入设置；不能把设计母版或静态截图当作实战验证。历史 585 项通过记录不替代自己本次的验证结果；未运行的检查直说未运行。本次未新增 CI。

新 clone 不具备 M04 原机器的 337 文件冻结快照，旧 `preview-m04.ps1`、`verify-m04.ps1` 不适用。请在导入后直接预览，不修改主入口：

```powershell
& $GodotPath --path . 'res://scenes/art_preview.tscn'
```

这条命令只启动独立场景，不代表旧快照保护已通过。构建按 [当前说明](.github/README.md) 使用独立输出与日志目录，避免 `build-m03.ps1` 覆盖 `reports/m03/export.log`。

## 提交、推送与 PR

先查看差异，只暂存本次任务的文件。以下以修改现有武器脚本为例；其他任务替换为自己的实际路径，并一并暂存相关 `.uid`、`.import` 和资源：

```powershell
Set-Location -LiteralPath 'C:\Dev\zero-boundary'
git status --short
git diff
git add -- 'scripts/combat/weapon.gd' 'scripts/combat/weapon.gd.uid'
git diff --cached --check
git diff --cached --stat
git diff --cached
git commit -m 'feat: 完善协议反馈'
git push -u origin HEAD
```

在 GitHub 仓库打开 **Pull requests → New pull request**，选择 `base: main` 和自己的工作分支。PR 写清改动目的、影响的场景/资源、本次引擎版本、实际执行的验证及结果；画面变化附截图，失败或未验证项明确列出。请朋友审阅后再合入 `main`，不要直接向 `main` 推送。

若发生场景冲突，由负责该场景的人在 Godot 中核对并解决，再重跑相关验证；不要只按“保留全部一侧”处理。不要对共享分支强推。私有协作不等于项目开源；保留 [第三方声明](LICENSES.md)，不擅自新增开源许可证或传播未获授权的素材。
