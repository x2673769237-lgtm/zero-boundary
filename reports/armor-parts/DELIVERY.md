# 四槽装甲部件交付

2026-11-08。角色外观分成头部、躯干、手臂和腿脚四槽，每槽有独立的透明图集及装备配置。原 44 张动作帧和 4 个持枪朝向已标记像素归属，15 张部件图集叠合后逐像素还原原图的可见部分。肩甲、袖子与手套归手臂槽，胸背甲和腰带归躯干槽。

![四向与倒地拆分](gpu/part-layers.png)

![正式场景独立换槽](gpu/part-swaps.png)

现有整套装备支持按槽混搭，也可注册专用透明部件。正式游戏的步枪和单手持物画面都已验证四槽替换。组件接口延续当前动画进度、单手原握点和能量状态，按 **4** 切换整套时恢复该套默认部件。将来背包可调用 `register_armor_part` 与 `equip_part`。见 [素材和接口说明](../../docs/ARMOR-PARTS.md)。

29 套回归共 18443 项断言通过。新增部件与内嵌包各验证 53 项，覆盖独立槽、整套恢复、原手位、能量进度和死亡姿势。独立 EXE 通过 180 帧 GPU 启动，资源审计 244 处引用零缺失。25 份构建关键文件与当前源码的哈希一致。见 [验证记录](verification-summary.json)。

新版在 `builds/armor-parts-final/ZeroBoundary.exe`，112360504 字节。SHA256 为 `FA63C8BF390E3E2D9641322DCA16B27D2435EFD1B95E4FBE4C00A44F62EF552B`。同字节程序和对照图已复制到原项目的同名目录。使用 `tools/build-armor-parts.ps1` 可重建。素材及源码同步至 [GitHub PR #1](https://github.com/x2673769237-lgtm/zero-boundary/pull/1)。
