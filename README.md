# Gojo-World-Clock

桌面世界时钟，支持城市风景、天气和节日。右键时钟选择「检查更新」。

[下载 4.2.5 · Apple Silicon](https://github.com/yikison/Gojo-World-Clock/releases/download/v4.2.5/Gojo-World-Clock-4.2.5-arm64.dmg) · [所有版本](https://github.com/yikison/Gojo-World-Clock/releases) · [从源码构建](BUILD.md)

建议 macOS 15 或更新版本。打开磁盘映像，退出旧版后把应用拖进「应用程序」。发布包未经过 Apple 公证，系统可能阻止打开。请核实来源和发布页 SHA-256。

## 应用内更新

4.1.0 可右键检查更新。更早的版本请手动安装一次。4.2.5 在启动和每 6 小时检查，唤醒或恢复联网后也会安排检查。选择稍后，同一版本 24 小时内不会重复自动提醒。可在检查结果窗口关闭或恢复自动检查。

更新提示会展示签名验证通过的新版说明。确认下载后，应用校验签名清单、文件名、大小和 SHA-256，再打开磁盘映像。退出旧版后将新版拖入「应用程序」替换。右键菜单可查更新日志。

检查会通过 HTTPS 向 GitHub 请求本项目的公开更新清单，下载时访问对应发布附件。GitHub 可看到 IP 和常规请求信息。更新器不发送个人文件、项目内容、对话或账号凭据。

## 发布维护

每次递增 CFBundleVersion（当前 78），同步版本号、更新日志和构建脚本。签名工具使用 CryptoKit Ed25519。独立发行者须在编译前修改 AppUpdater.swift 的仓库地址和公钥。首次在仓库外生成自己的私钥并离线备份，后续沿用同一把私钥。

```sh
umask 077
# 仅首次运行，参数指向不存在的私钥文件
swift Sign.swift "$HOME/.Gojo-World-Clock.key"
# 在安装包目录执行，按实际版本修改参数和脚本路径
swift Sign.swift "$HOME/.Gojo-World-Clock.key" 4.2.5 78 Gojo-World-Clock-4.2.5-arm64.dmg > update.txt
swift Sign.swift "$HOME/.Gojo-World-Clock.key" --notes CHANGELOG.md 78 > notes.txt
```

将 DMG、notes.txt 和 update.txt 一同上传到 v4.2.5 格式的 GitHub Release 草稿，核对后设为最新正式版。单独推送代码不会触发用户更新。

## 许可

原创代码采用 [MIT](LICENSE)。照片、图标、数据和第三方组件沿用各自的授权，分发前请核对相关许可。
