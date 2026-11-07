# 能量武器交付

2026-11-08。正式游戏中的 AR-08 裂隙步枪和 K-9 脉冲手枪已使用自动补能。可用能量耗尽后，枪体亮橙并自动从备用池充能。步枪用时 1.4 秒，手枪用时 1.1 秒。两池耗尽时亮红，充能完成后恢复蓝色。HUD 同步显示状态和进度。充能期间保持原持枪动作。

![两把武器的蓝色就绪、橙色补能、红色耗尽和补给后恢复](gpu/energy-colors.png)

出生点左上方的补给点可以重复使用。靠近按 **E**，两把枪的当前能量和备用能量都补满。两枪独立储能，收起的枪仍可完成自动充能。补给点位置及 HUD 见 [完整游戏截图](gpu/energy-supply.png)。

28 套回归共 18390 项断言通过。新增能量测试覆盖实枪自动补能、储能守恒、暂停、完全耗尽、实际 E 键补给和 HUD。正式场景 GPU 检查 24 项、内嵌包检查 21 项均通过。独立 EXE 运行 180 帧完成启动验证，资源审计 211 处引用零缺失。见 [验证记录](verification-summary.json)。

可运行文件在 `builds/energy-weapons-final/ZeroBoundary.exe`，共 112263680 字节。SHA256 为 `05F4FBA74D5F67C73418A4A157FE3C5B80B25B3E43EEC438D292D9D84DFE1E6A`。原项目同名构建目录含相同 EXE、操作说明与截图。重建使用 `tools/build-energy-weapons.ps1`。源码和配置同步至 [GitHub PR #1](https://github.com/x2673769237-lgtm/zero-boundary/pull/1)。
