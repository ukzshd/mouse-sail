<p align="center"><img src="docs/icon.png" width="96" alt=""></p>
<h1 align="center">MouseSail</h1>
<p align="center">按住鼠标侧键拖动，就能滚动页面、切换桌面或打开调度中心。</p>
<p align="center"><a href="https://github.com/ukzshd/mouse-sail/releases/latest">下载 Apple 芯片版</a> · <a href="README.md">English</a> · <a href="LICENSE">MIT</a></p>

<p align="center"><img src="docs/settings-zh.png" width="520" alt="MouseSail 侧键、拖动方向和滚轮设置"></p>

## 开始使用

需要 **macOS 27 或更新版本**。已在 Apple 芯片、macOS 27.3 上测试构建。界面支持简体中文和英文。

1. 从 [发布页](https://github.com/ukzshd/mouse-sail/releases/latest) 下载 **arm64 ZIP**，解压后将 MouseSail 拖入「应用程序」。先退出其他鼠标映射工具。
2. 打开 MouseSail，点击「前往授权」，在「系统设置 → 隐私与安全性 → 辅助功能」中允许访问，返回后点击「启用」。
3. 点击菜单栏的鼠标图标即可打开设置、暂停或退出。应用不会常驻程序坞。

下载包使用临时签名，未经 Apple 公证，macOS 可能拦截。也可以选择在本机编译。

## 默认操作

| 按键 | 单击 | 按住拖动 |
| --- | --- | --- |
| 侧键 4 | 粘贴 | 任意方向滚动，在支持的浏览器中滑动导航 |
| 侧键 5 | 复制 | 左右切换桌面，上滑打开调度中心，下滑查看应用窗口 |
| 中键 | 系统默认 | 系统默认 |

鼠标按键编号可能不同，可以在设置中交换映射。「按功能」模式下，双指滚动跟随滚轮反转，切换桌面保持原方向。滚动速度、平滑滚动和拖动灵敏度可以单独调整。

## 本机编译

安装 Xcode Command Line Tools 后，在仓库根目录执行以下命令。

```sh
./build.sh
open .build/MouseSail.app
```

构建脚本会自动运行测试，测试期间不会向桌面发送输入。无需第三方依赖或开发者账号。[开发说明](docs/development.md) 包含打包与实机检查步骤。

## 隐私与兼容性

MouseSail 监听鼠标事件，通过模拟快捷键执行单击操作。程序不采集键盘输入，不读取剪贴板内容，也不上传使用数据。macOS 可能显示键盘和鼠标访问提示。

程序放行触控板等连续滚动事件，部分高精度鼠标也可能被放行。桌面手势依赖系统私有接口，系统更新可能影响兼容性。

手势实现参考了 [Mac Mouse Fix 2.2.6](NOTICE.md)。
