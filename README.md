# Gojo-World-Clock

桌面世界时钟，支持城市风景、天气和节日。右键时钟选择「检查更新」。

[下载 4.1.0 · Apple Silicon](https://github.com/yikison/Gojo-World-Clock/releases/download/v4.1.0/Gojo-World-Clock-4.1.0-arm64.dmg) · [所有版本](https://github.com/yikison/Gojo-World-Clock/releases) · [从源码构建](BUILD.md)

建议 macOS 15 或更新版本。打开磁盘映像，退出旧版后把应用拖进「应用程序」。发布包未经过 Apple 公证，系统可能阻止打开。请核实来源和发布页 SHA-256。

## 应用内更新

旧版须手动安装此版一次。此后在启动时检查更新，成功后 24 小时内不重复自动检查。可在检查结果窗口关闭或恢复自动检查。点击下载后，应用验证签名清单、文件名、大小和 SHA-256，再打开磁盘映像。安装由你确认完成。

检查会通过 HTTPS 向 GitHub 请求本项目的公开更新清单，下载时访问对应发布附件。GitHub 可看到 IP 和常规请求信息。更新器不发送个人文件、项目内容、对话或账号凭据。

## 发布维护

每次递增 CFBundleVersion（当前 68），同步版本号、更新日志和构建脚本。签名工具使用 CryptoKit Ed25519。独立发行者须在编译前修改 AppUpdater.swift 的仓库地址和公钥。首次在仓库外生成自己的私钥并离线备份，后续沿用同一把私钥。

```sh
umask 077
# 仅首次运行，参数指向不存在的私钥文件
swift Sign.swift "$HOME/.Gojo-World-Clock.key"
# 在安装包目录执行，按实际版本修改参数和脚本路径
swift Sign.swift "$HOME/.Gojo-World-Clock.key" 4.1.0 68 Gojo-World-Clock-4.1.0-arm64.dmg > update.txt
```

将 DMG 和 update.txt 一同上传到 v4.1.0 格式的 GitHub Release 草稿，核对后设为最新正式版。单独推送代码不会触发用户更新。

## 许可

原创代码采用 [MIT](LICENSE)。照片、图标、数据和第三方组件沿用各自的授权，分发前请核对相关许可。
