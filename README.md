<p align="center">
  <img src="Resources/logo.png" width="128" height="128" alt="QuickNewFile Logo">
</p>

<h1 align="center">QuickNewFile</h1>

<p align="center">
  极轻量的 macOS 顶部菜单栏工具，为访达（Finder）两指点击/右键菜单原生加入「新建文件」功能。
</p>

---

## 特性

- **纯原生、极低内存占用**：基于 Objective-C + AppKit 与系统 `FinderSync` 扩展构建，无 Electron/SwiftUI 额外运行时开销，待机 CPU `0.0%`，主程序内存约 `16 MB`、扩展约 `6 MB`。
- **隐藏于顶部菜单栏**：不占用 Dock 栏位（`LSUIElement = true`），退出时可自动停用扩展以释放全部扩展内存。
- **直接输入文件名**：默认在点击新建模板后弹出轻量输入面板（支持快捷键回车创建 / Esc 取消，自动避开重名并只选中文件名前缀），也可一键切换为无弹窗直建。
- **支持常见办公文档与代码模板**：
  - 默认启用：`.txt`、`.md`、`.docx`、`.xlsx`、`.pptx`、`.ppt`、`.py`、`.sh`（自动赋予 `+x` 权限）、`.json`
  - 内置可选（可在设置中按需勾选）：`.doc`、`.xls`、`.rtf`、`.csv`、`.yaml`、`.html`、`.xml`
  - 支持导入任意本地文件（如自定义 `.docx` / `.pptx` / `.pages` 模板）及自定义文本模板。
- **三种右键菜单模式**：子菜单模式（默认）、极速弹窗模式、一键直建模式。

## 快速构建与安装

仅需 macOS Command Line Tools（`clang`、`swiftc`、`python3`、`iconutil`）：

```bash
git clone git@github.com:QianqiuerQS/QuickNewFile.git
cd QuickNewFile
./build.sh --install --launch
```

安装完成后应用位于 `/Applications/QuickNewFile.app`，会自动注册并启用 Finder 扩展。

## 运行测试

```bash
mkdir -p build
clang -Os -Wall -Wextra -Wno-unused-parameter -Werror=implicit-function-declaration -fobjc-arc -framework Foundation Shared/QNFConfig.m Shared/QNFFileCreator.m Tests/run_tests.m -o build/run_tests && ./build/run_tests && rm -f build/run_tests
clang -Os -Wall -Wextra -Wno-unused-parameter -Werror=implicit-function-declaration -fobjc-arc -framework Cocoa -framework FinderSync Shared/QNFConfig.m Extension/FinderSync.m Tests/test_ext.m -o build/test_ext && ./build/test_ext && rm -f build/test_ext
```

## 目录结构

- `Shared/`：跨进程共享配置（`QNFConfig`）与原子化文件创建器（`QNFFileCreator`，`O_CREAT | O_EXCL` 防覆盖）
- `Extension/`：Finder Sync 扩展（`FinderSync.m`）
- `Host/`：菜单栏主程序、悬浮命名面板、模板设置窗口与扩展管理
- `Resources/`：`Info.plist`、沙盒权限描述及应用 Logo
- `scripts/`：矢量连续曲率圆角图标生成器（`gen_icon.swift`）与标准空白文档模板生成器（`gen_templates.py`）
- `Tests/`：配置、文件创建与扩展 XPC 回调单元测试

## License

[MIT](LICENSE)
