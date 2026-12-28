# 阶段1美术素材记录

2026-12-24，通过内置 image_gen 生成，未下载第三方插画。素材保存在 Assets.xcassets，两个平台共用。尚未进行独立法律许可审查，不声称AI图像具有独占版权。

- Island：无文字的绘本海岸背景，未亮灯的灯塔、石阶、长椅、信封、雏菊，暖金夕阳与青绿海面。提示词：production portrait 2:3 storybook coastal island, gouache paper texture, unlit lighthouse upper right, cottage, winding stone path, sea left, bench and envelope, foreground grass, no characters/text/UI.
- Ali：透明背景的橙色狐狸、奶油白胸口与尾尖、苔绿围巾、坐姿持未点亮提灯。提示词：transparent full-body orange fox, green scarf, cream muzzle/chest/tail tip, sitting three-quarter facing right, curious tender smile, holding unlit antique lantern, warm gouache, no background/text.

本轮分层：场景背景、透明角色、程序暖光层、原生文字与控件。天空、海面、建筑尚未逐项拆分；五节点永久变化、角色多表情、正式动作教程仍待后续制作。暖光层只是视觉预览，不表示真实事件完成。

## 阶段3场景

内置 image_gen 基于现有 Island 背景制作 IslandBase：只去掉长椅信封，其余构图与未点亮灯塔保留。初始场景使用 IslandBase，第一事件后切到原含信封背景；玻璃、旗杆与金色/蓝色旗帜、三处灯点、小船及灯塔光束为独立 SwiftUI Canvas 图层。提示词：remove only the sealed envelope from bench, keep everything else unchanged, unlit lighthouse, no new text/UI/characters。PNG导出复用相同原生场景与字体，未下载第三方素材。

## 阶段5：五场景与三居民

内置image_gen各生成一个独立素材，均保存为工程资产：Station（车站）、Garden（温室）、PostOffice（邮局）、Mountain（山顶）、Festival（灯会广场）；Xiaoman（蓝帽邮差兔）、Taitai（围裙刺猬）、Mianmian（猫头鹰）。角色为透明PNG，以阿栗原图作为画风参考。没有下载第三方图片。

场景提示：portrait 2:3 production storybook background, warm detailed gouache, cream/sage/amber/sea-blue, main architecture upper right, open foreground for separate characters, quiet unrestored coastal station/overgrown greenhouse/closed post office/old hilltop bridge/quiet square with unlit paper lanterns, no characters/UI/text/watermarks。

角色提示：single full-body cream rabbit in muted blue cap with mailbag and envelope / warm brown hedgehog in sage apron holding seedling pot / calm gray-brown owl with amber eyes and sage ribbon on branch, hand-painted texture matching Ali reference, genuine transparent background, no text/UI。

修复状态是独立原生图层：车站时钟、车票、站牌、长椅与列车；温室入口、幼苗、雨水、新叶和开花；邮局投递、信格、邮戳、桌灯与营业牌；山路、桥灯、旧照、休息处与观景灯；邀请语、花台、居民纸灯、预留座位与海湾灯串。部分细节采用原生象形图层，背景不需要逐事件重新下载。


## 阶段6：小物与植物

新增 DecorationsAtlas / PlantsAtlas 两张原创透明精灵图集，由内置 image_gen 生成，复制到工程Assets.xcassets内离线使用。装饰图集为2列5行（花盆、风铃、长椅、花坛、门牌、路灯、海报、地毯、野餐篮、观星垫），植物为2列4行（雏菊/向日葵各四阶段）。原图保留透明度，不覆盖先前素材；原生视图按格裁切显示。

风格提示：warm hand-painted gouache storybook coastal island, moss green, cream, golden ochre, consistent soft three-quarter perspective, transparent RGBA, centered isolated objects, no text, no UI. 植物依次为种子、幼苗、新叶含花苞、开花。

生成源：exec-7f96f091-6bcd-46d0-a82c-c3386cb3d320.png 与 exec-3d8e1dad-5dee-4204-a70b-b8b9180e1172.png，位于本会话generated_images目录；工程副本为实际运行资源。
