# 持枪肩甲与装甲外观交付

2026-11-08 完成。持枪动作现在分层绘制袖子、肘部、前臂、手套与当前装甲的肩甲。原问题在16种持枪角度测试中复现12次，原因是整段袖子覆盖了头胸图上的肩甲。

按 **4** 切换巡行装甲和沙灰装甲。左上角显示装备名称。两套采用同一基础造型和不同配色，用于验证换装流程。自定义装甲可提供自己的头胸、肩甲区域与原动画图集，通过外观装备接口接入。见 [装甲接入说明](../../docs/ARMOR-APPEARANCES.md)。

![沙灰装甲在步枪、手枪和单手持物时的四向画面](gpu/urban-equipment.png)

[巡行装甲四向画面](gpu/scout-equipment.png) · [移动换弹](gpu/urban-moving-reload.png) · [倒地外观](gpu/armor-death.png) · [完整游戏画面](gpu/urban-main.png)

切换外观时，原动画阶段、步频、换弹和弹药继续运行。单手道具使用当前装甲的完整原动作与手位。两套装甲属于外观装备，现行战斗属性沿用原游戏数值。

27套测试共18347项断言全部通过，包括519项肩甲分层和159项换装测试。真实主场景GPU检查287项、内嵌资源检查237项，均零失败。独立EXE通过180帧GPU启动，资源审计204处引用零缺失。17份源码和资源与构建源的哈希一致。见 [验证记录](verification-summary.json)。

可运行文件为 `builds/modular-armor-final/ZeroBoundary.exe`，112255736字节。SHA256 为 `AFD252B22F8A8A1D0F37A935E0DF10761F0D7B899789F4AB2F962AAC24B5E6BC`。已将同字节程序、快速说明和对照图复制到原项目的同名构建目录。重新构建使用 `tools/build-modular-armor.ps1`。

源码、配置和游戏画面在 `codex/player-animations` 分支的 [PR #1](https://github.com/x2673769237-lgtm/zero-boundary/pull/1)。
