# 锋卫试装交付

2026-11-08。生成角色的四向头盔、胸甲、肩甲、手套与腿脚已适配为游戏用的四张替换图集。使用原 48×48 动作坐标、透明轮廓和手位，继续通过 96×96 等效细节网格绘制。素材与完整生成提示词见 [试装说明](../../docs/VANGUARD-TRIAL.md)。

按 **5** 试装，再按 **5** 还原此前整套与四槽搭配。按 **4** 在巡行、沙灰和锋卫之间轮换。试装延续当前动作、武器、储能和人物大小。

![正式主场景中的巡行与锋卫](gpu/scout-vanguard-comparison.png)

[三类装备四向画面](gpu/vanguard-equipment.png) · [行走、受击与倒地](gpu/vanguard-actions.png) · [实际开火与枪口](gpu/vanguard-muzzles.png)

31 套回归共 19473 项断言通过。正式 GPU 检查 442 项，内嵌包检查 85 项，均零失败。独立 EXE 完成 180 帧启动验证，资源审计 257 处引用零缺失。见 [验证记录](verification-summary.json)。

新版 `builds/vanguard-final/ZeroBoundary.exe` 共 113385624 字节，SHA256 为 `6EE189A2637D8FB95D56338177975F6F89561BBB8E68863581E4630D41095BFD`。同字节程序、操作说明和对照图已复制到原项目同名目录。重建使用 `tools/build-vanguard.ps1`。源码和素材同步至 [GitHub PR #1](https://github.com/x2673769237-lgtm/zero-boundary/pull/1)。
