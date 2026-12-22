# 圣诞游乐场

![圣诞游乐场全景预览](Assets/Playground.jpg)

一个放在 macOS 桌面上的可交互圣诞游乐园。你可以在桌面上欣赏会动的摩天轮、旋转木马、过山车、茶杯和冬日小景，也可以打开圣诞市集，挑选甜点和热饮。

点击设施即可互动。旋转木马、过山车和茶杯可以启动或暂停，企鹅会跳跃，雪橇和小马会加快动作，商店里的商品可以放大查看。菜单栏中的“声音”可以控制静音、音量和环境声。

## 系统要求

- macOS 14 Sonoma 或更高版本
- Apple silicon Mac（M1、M2、M3、M4 等）

## 安装和启动

### 方式一：克隆项目后启动

需要安装 Swift 6。打开终端后执行：

```sh
git clone https://github.com/Cyurainya/Christmas-Amusement-Park.git
cd Christmas-Amusement-Park
./build_app.sh
open ChristmasPlayground.app
```

### 方式二：下载打包版本

下载项目中的 [ChristmasPlayground-macOS.zip](ChristmasPlayground-macOS.zip)，解压后双击 `ChristmasPlayground.app` 即可启动。

如果 macOS 首次阻止打开应用，请在“系统设置 → 隐私与安全性”中选择“仍要打开”。

## 退出应用

点击菜单栏里的闪光图标，可以隐藏桌面场景或退出应用。
