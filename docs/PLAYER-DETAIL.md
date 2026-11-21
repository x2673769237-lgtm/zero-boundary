# 角色像素细节和体型

游戏角色在原 48×48 动作网格上使用二倍密度的像素细节渲染。每个原像素可以显示四个细节格，装甲斜边根据相邻色块修饰。材质亮暗使用 [高清生成参考](../art/protagonist/detail/player-detail-reference.png) 的胸甲纹理采样。原图集继续提供动作和部件边界，细节层同时用于持枪、单手持物和倒地。

按 **`-`** 缩小、**`+`** 或 **`=`** 放大、**`0`** 恢复 100%。小键盘加减也可用。显示大小范围 85%～140%，脚底作为缩放中心，枪、手套、道具和遮挡轮廓一起调整。物理碰撞使用原角色尺寸。子弹从调整后的枪口发射。

原尺寸是 100%。实际屏幕上能看到的细节取决于窗口分辨率和人物尺寸。角色四槽的透明图集和换装接口仍见 [部件说明](ARMOR-PARTS.md)。

![同尺寸像素细节](../reports/player-detail/gpu/pixel-detail.png)

![主场景中的三种体型](../reports/player-detail/gpu/size-comparison.png)

新版为 `builds/player-detail-final/ZeroBoundary.exe`。双击运行后按 **1 / 2 / 3** 切换装备、**4** 切换整套、靠近补给点按 **E** 补能。构建使用 `tools/build-player-detail.ps1`。
