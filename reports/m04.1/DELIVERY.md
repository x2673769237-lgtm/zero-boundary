# M04.1 独立美术工程预览交付

日期：2026-11-06（Asia/Shanghai）。结论：M04.1完成，停在独立预览；尚未制作M04.2正式PNG，也未接入主场景。

## 运行

工程根目录双击 `启动M04.1美术预览.cmd`，或在PowerShell执行：

```powershell
Set-Location -LiteralPath 'C:\Users\Administrator\Documents\ChatGPT\禁区掠夺者：零界'
& '.\tools\preview-m04.ps1'
```

启动器先检查原337文件，再将项目复制到 `.tools/m04-validation/preview-*` 独立副本导入/启动 `res://scenes/art_preview.tscn`。关闭窗口后再次核对原文件。使用工程已有Godot，不下载引擎、不修改主入口。左右方向键切七箱，1/2/3切北侧/南侧/透明对照，G切网格/锚点，N切霓虹色彩注解；按钮提供相同操作。

## 交付内容与边界

- 新增独立Node2D场景、JSON素材规格、视觉代理、启动/隔离验证工具及测试。
- 保留箱体真实地图坐标，通过CanvasLayer变换显示到预览板；复用原CargoVisual、Depth、ActorShadow和玩家遮挡轮廓。没有Camera2D、碰撞对象、真实Player/Enemy、Health、Weapon、Projectile或协议运行态。
- 七箱原位占地/高度、角色48×48画布和脚底、武器64×16及旋转锚点、四向墙高、七角色色板和五类计划PNG均有规格记录。
- 画面中的角色矩形、网格和线条是工程样板。五类PNG状态均为planned；不能把截图当作完成的霓虹美术或真实战斗验收。
- 未修改任何本轮前已存在的项目文件、缓存、旧报告、旧构建或Git元数据；无提交、推送、reset、clean或删除未跟踪文件。

规格详见 `docs/M04-ART-IMPLEMENTATION.md`，清单为 `art/m04/manifest.json`。

## 实际验证

所有Godot导入、测试和GPU运行均在隔离副本；原根目录不运行Godot。引擎实际版本为 `4.7.2.stable.official.ed1daf0bf`。

| 项目 | 实际结果 | 证据 |
|---|---|---|
| 开发前旧基线 | 13套585检查，0失败；17日志无Error/Warning | baseline/ |
| 最终旧套件 | 585检查，0失败；原verify的17调用成功 | runs/verify-20261106-110605-943-9312e8/ |
| 新预览契约 | 185检查，0失败 | 同次运行tests-m04-art.log |
| 独立场景入口smoke | 120固定帧，退出0、无Error/Warning | 同次运行preview-smoke.log |
| Windows PowerShell兼容 | 最终完整verify由Windows PowerShell 5.1执行并通过 | 同次运行summary.json |
| GPU默认1280×720 | 17检查，0失败，无Error/Warning | gpu-console.log、gpu/顶层4张PNG |
| GPU原尺寸960×540 | 17检查，0失败，无Error/Warning | gpu-960x540-console.log、对应目录顶层4张PNG |
| GPU缩放1600×900 | 17检查，0失败，无Error/Warning | gpu-1600x900-console.log、对应目录顶层4张PNG |
| 资源路径静态审计 | 42源文件、36脚本、5场景、124引用，缺失0 | resource-audit.json |
| 原文件保护 | 337/337 SHA256一致，包含原.godot、旧报告与旧builds | baseline-manifest.json、protection-final.json |

GPU51项为三种窗口尺寸各17项，不合并进585或185；本轮GPU运行没有出现M03历史WASAPI警告，但没有据此宣称已修复声卡兼容问题。未重新构建EXE，因为本阶段交付为独立Godot预览，原M02/M03产物未触碰。

12张规范路径截图已逐图观察：三个尺寸均检查了箱北透明/原轮廓、箱南前景/不透明、最高第4箱对照，以及关闭辅助线/霓虹示意。文字、按钮和样本未见裁切或遮盖；默认4/3及1600窗口5/3均为非整数缩放，不承诺物理像素等宽。没有进行真实战斗美术、连续窗口拖拽、其他GPU/DPI设备或人耳音效验收。

## 先失败、负例和独立审查

- 入口未实现时，测试真实返回3检查/3失败/退出1：m04-art-red.log。
- 首轮完整功能182/0：m04-art-green.log。JSON解析数值为float，数组与整数数组直接比较不等；改为逐项数值比较，未降低规格断言。
- 空/重复色板角色及半像素计划画布的回归，真实185检查/3失败 → 185/0：m04-art-validation-red.log、m04-art-validation-green.log。
- 格式错误JSON、错误阶段的实际入口均退出1：invalid-manifest-results.json。对应日志中的ERROR是预期拒绝证据，不属于成功套件诊断。
- 保护工具拒绝错误哈希、原缓存错误哈希、路径越界和不完整清单：guard-negative-results.json。使用错误期望值测试，没有修改原被保护文件。
- 独立审查指出原.godot保护遗漏、其他窗口尺寸证据不足、JSON三处拒绝缺口；已修复并复核闭合，未发现仍需修正项。
- runs/中的早期失败或311项保护摘要是保留的中间记录；本报告只以最后的337项完整验证为最终证据。GPU目录内重复复制产生的嵌套目录为中间留存；规范截图为各GPU目录顶层的north/south/cargo-04-compare/guides-off四张图。

## 备份与回退

当前M03最终状态已在实施前完整保存到：

```text
C:\Users\Administrator\Documents\ChatGPT\禁区掠夺者：零界\.tools\backups\m04.1-20261106-184930
```

337原文件（排除.git、.tools）复制后逐项SHA256核验。副本自带snapshot-manifest.json，阶段报告内留有同一清单baseline-manifest.json。本轮原文件没有改动，停止使用新预览即可回到原使用方式；不要用旧M03开发前备份覆盖现工程。新增目录和验证副本均保留，不自动清理用户未跟踪文件。

再次验证：

```powershell
Set-Location -LiteralPath 'C:\Users\Administrator\Documents\ChatGPT\禁区掠夺者：零界'
& '.\tools\verify-m04.ps1'
```

验证会新建唯一副本和日志目录，检查所有337原文件并解析每套旧断言数，不会重录或覆盖原保护基线。

后续M04.2制作五类环境/界面素材；M04.3制作角色/枪械视觉预览；M04.4正式接入仍需单独审批。本轮到M04.1停止。
