# 构建 Gojo World Clock

在 Apple Silicon Mac 上使用 macOS 15 或更高版本、Xcode 16.4 命令行工具（Swift 6.1.2）及 Python 3.9 或更高版本。在仓库根目录运行

```sh
python3 build.py
```

脚本通过 HTTPS 从 [4.2.5 Release](https://github.com/yikison/Gojo-World-Clock/releases/tag/v4.2.5) 下载约 330 MB 的资源镜像。同时下载并校验 Sparkle 2.11.2。本地已有该镜像和输出目录内的 sparkle.zip 时可离线构建

```sh
python3 build.py --assets ~/Downloads/Gojo-World-Clock-4.2.5-arm64.dmg --out build-local
```

脚本只读挂载镜像，按相对路径和文件内容核对内置的资源集合 SHA-256，使用仓库内的 WorldUI.json，通过 WorldIcon.swift 绘制 10 个尺寸的应用图标，重新生成日志和着色器，保留作者署名和许可文件。照片、图标、节日和城市数据沿用各自的许可。脚本按文件名排序拼接 Sources/Cinema 下的 Metal 源码，覆盖旧版着色器，再编译 Swift 源码。旧应用的可执行文件不会进入新包。

默认输出为 `build/Gojo-World-Clock-4.2.21-arm64.dmg`。构建采用本机临时签名，打包前执行严格签名验证，不做 Apple 公证，不安装或启动应用。重复构建时用 `--out` 指向新目录，避免覆盖旧镜像。

## 检查构建结果

```sh
hdiutil verify build/Gojo-World-Clock-4.2.21-arm64.dmg
shasum -a 256 build/Gojo-World-Clock-4.2.21-arm64.dmg
```

磁盘镜像包含构建时生成的元数据，每次本地构建的摘要可能不同。下载正式版时请核对对应发布页的校验值。
