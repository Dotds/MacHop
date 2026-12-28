<p align="center">
  <img src="docs/images/icon.png" width="108" alt="MacHop 图标">
</p>

<h1 align="center">MacHop 简体中文版</h1>

<p align="center">把指针移出 Mac 屏幕边缘，就能直接在旁边的 iPhone 上点击、滚动和打字。<br>手机显示自己的画面，无需安装额外的 App。</p>

<p align="center">
  <b><a href="https://github.com/Dotds/MacHop/releases/latest/download/MacHop-zh-CN-1.3.0.zip">下载 MacHop 中文版 1.3.0</a></b> · <a href="https://github.com/Dotds/MacHop/releases/latest">发布说明与校验值</a> · <a href="https://github.com/Dotds/MacHop/archive/refs/heads/zh-Hans.zip">源码</a> · <a href="#首次连接">首次连接</a> · <a href="#从源码构建">从源码构建</a> · <a href="https://github.com/1benwheeler/MacHop/tree/v1.3.0">原版项目</a>
</p>

<p align="center">
  <img src="docs/images/zh-Hans/phone.png" width="760" alt="中文设备位置页面，可拖动 iPhone 确定跨屏位置">
</p>

## 下载与安装

适用于 macOS 14 或更高版本，支持 Apple 芯片和 Intel 芯片。下载 **MacHop-zh-CN-1.3.0.zip**，解压后将 `MacHop.app` 拖到“应用程序”。如果已安装原版，请先退出并备份旧应用。

本版使用项目自签名证书，未经 Apple 公证。可在[发布页](https://github.com/Dotds/MacHop/releases/latest)核对 SHA-256，也可以[从源码构建](#从源码构建)。

## 首次连接

以下界面截图来自应用的演示模式。

1. 在 Mac 和 iPhone 上登录同一个 Apple 账户，并打开两台设备的蓝牙。
2. 打开 **MacHop 中文版**，允许蓝牙访问。在“系统设置 → 隐私与安全性 → 辅助功能”中允许中文版使用键盘和指针。中文版沿用原版的设置。签名变化后，系统可能要求重新授权。
3. 将 iPhone 放在旁边并保持解锁。在设置向导中点 **选择你的 iPhone**，选中自己的手机。
4. 在手机上打开 **设置 → 辅助功能 → 触控 → 辅助触控**，然后回到 Mac 点 **已开启**。
5. 将指针从 Mac 屏幕右边缘的中部向外推，看到手机上的圆形指针后试着点按。要从其他方向进入，请在 **我的 iPhone** 页面拖动手机示意图，让它与实际摆放位置一致。
6. 可以跳过手势设置。仅想试用时，可取消勾选 **登录时打开 MacHop**。

<p align="center">
  <img src="docs/images/zh-Hans/setup.png" width="720" alt="中文设置向导和可选的手势设置">
</p>

如果辅助功能开关已打开，设置向导仍停在授权步骤，请退出 MacHop，在“系统设置 → 隐私与安全性 → 辅助功能”里移除旧的 MacHop 条目，再从“应用程序”重新添加并允许当前版本。

## 日常使用

| 操作 | 方法 |
| --- | --- |
| 切换到手机或原路返回 | 将指针推过两台设备相邻的屏幕边缘，或按 ⌃⌥⌘I |
| 随时返回 Mac | 按 Control + Option + Command + Esc |
| 用中文打字 | 点按手机上的输入框，在 iPhone 上切到中文输入法。候选词由手机处理 |
| 防止误入手机 | 在 **我的 iPhone** 中调高 **跨屏阻力** |
| 指针方向不对 | 检查横竖屏和灵动岛的位置，必要时点 **翻转** |
| 滚动页面 | 在 **滚动** 中选择拖动或滚轮模式，也可以按住鼠标拖动 |
| 暂时停用 | 关闭菜单栏顶部的开关 |

MacHop 通过低功耗蓝牙把 Mac 模拟成外接键盘和鼠标。只给可信的构建授予辅助功能权限。菜单中的更新和反馈链接指向本仓库。拷贝诊断信息后，请先检查内容再决定是否提交。

手机上的圆形指针由 iOS 绘制。屏幕唤醒后仍需正常解锁。跨设备文件传输请使用隔空投送。隐藏 Mac 指针依赖非公开的 macOS 功能，系统升级可能影响兼容性。

## 从源码构建

安装支持 Swift 6.2 的 Xcode 或命令行工具。中文版维护在 `zh-Hans` 分支，`main` 保留上游代码。

```sh
git clone --branch zh-Hans https://github.com/Dotds/MacHop.git
cd MacHop
scripts/test.sh
scripts/setup-signing.sh
scripts/build.sh
open build
```

首次安装可以将 `build/MacHop.app` 拖到“应用程序”。首次运行 `scripts/setup-signing.sh` 时会创建本机专用签名证书和独立钥匙串。后续构建会复用此身份，避免每次重编译都变更签名。下载版与自行构建版使用不同的证书，切换时可能需要重新授权。

如果需要替换原版，请执行 `scripts/install.sh`。脚本会把原版和可用的偏好设置备份到 `~/Library/Application Support/MacHop/Backups/`。要恢复英文版，请退出 MacHop，解压备份中的 `MacHop.app.zip`，将其中的应用移回“应用程序”。备份的偏好设置可能包含设备信息，请妥善保管。

自动化测试使用模拟 iPhone，无法代替真机配对和输入测试。要在不启用蓝牙和输入捕获的情况下检查中文页面，可执行以下命令。

```sh
scripts/snapshot.sh build/screenshots --app "build/MacHop.app"
```

## 版本与许可

本项目由 Dotds 基于 [Ben Wheeler 的 MacHop v1.3.0](https://github.com/1benwheeler/MacHop/tree/v1.3.0) 修改。2026 年 12 月 28 日的改动包括简体中文界面、权限说明、原版备份与替换流程、中文界面测试。另采用上游的[测试脚本修复](https://github.com/1benwheeler/MacHop/commit/45e23b1f8f0df35647977be39648f0ffb0e79a88)、[机型读取修复](https://github.com/1benwheeler/MacHop/commit/f2dc6c101e9237179727fcb0e7ea4607139b781f)与[截图脚本](https://github.com/1benwheeler/MacHop/commit/35a6601)。

保留原作者署名和 [AGPL-3.0-only 许可证](LICENSE)。向他人分发修改版时，需按许可证提供对应源码。蓝牙键盘和指针布局借鉴了 jqssun 的 [BT Remote](https://github.com/jqssun/darwin-bt-remote)，详见[第三方声明](THIRD-PARTY-NOTICES.md)。

[技术架构](docs/ARCHITECTURE.md) · [安全说明](SECURITY.md) · [开发说明](CONTRIBUTING.md)
