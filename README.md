# PageWalker

PageWalker 是一个离线长文本阅读原型。阅读中文 TXT 时，像素地图跟随已读段落显示当前位置、计划目的地和行走轨迹。点击「查看足迹」可从触发移动的原句跳回相应段落。

## 试读《河谷来信》

打开应用后，用底部按钮、进度条或键盘方向键切换段落。第二段出现「准备去旧木桥」，人物仍留在旅店。第三段踏上桥后，地图才更新位置。第四段回忆中的雪城不会加入路线。回到第二段时，足迹中也不会出现后面的行程。

Windows 右上角的小窗按钮可以打开置顶地图，按 Esc 或点击展开按钮恢复阅读器。小窗需要手动翻段。手机上用顶部文件图标导入，更多菜单可以打开示例、调整字号和收起地图。

- 支持 UTF-8 TXT，每份最多 4 MiB、8 万行。长段落会继续切分。
- 阅读进度按文件内容保存。启动时默认打开示例，重新选择同一份 TXT 即可续读。应用只保存段落序号，不保存导入的正文副本。
- 自带河谷场景使用预设坐标。其他地点按首次出现顺序循环分配 8 个示意点，大量地名会重叠。地图显示最近 64 次到访，足迹保留截至当前段落的所有到访记录。
- 目前用移动词和上下文规则跟踪一条路线，可能误判多人、转述和复杂句。尚未实现真实地理推断、矛盾消解、跨应用 OCR、Android 悬浮窗或模型抽取。

## 构建

本机验证环境包括 Rust 1.95、Flutter 3.50.4（Dart 3.14.4）、Visual Studio 2022 C++ Build Tools、JDK 21、Android SDK 36 和 NDK 28.2.13676358。使用 Flutter 命令构建时，Windows CMake 和 Android Gradle 会自动调用 Cargo 构建原生库。

在仓库根目录运行以下命令可查看示例的 JSON 解析结果。也可以把本地 UTF-8 TXT 路径传给命令行程序。

```powershell
cargo run --release --locked
cargo run --release --locked -- "app/assets/story.txt"
```

在 Windows 上运行阅读器或打包桌面版。

```powershell
Set-Location app
flutter pub get
flutter run -d windows
flutter build windows --release
```

从仓库根目录构建 Android 通用 APK。当前原型使用本机调试密钥签名，仅用于本地测试。最低 Android API 为 24。

```powershell
rustup target add aarch64-linux-android armv7-linux-androideabi x86_64-linux-android
Set-Location app
flutter pub get
flutter build apk --release
```

Windows 运行时需保留整个 `app/build/windows/x64/runner/Release/`，包括 DLL 和 data。Android 产物位于 `app/build/app/outputs/flutter-apk/app-release.apk`。

## 源码入口

| 文件 | 职责 |
| --- | --- |
| `src/lib.rs` | 声明模块，统一导出公开类型、解析函数和 C 接口 |
| `src/model/mod.rs` | 定义可序列化的 `Book`、`Page` 和 `Stop` |
| `src/text/mod.rs` | 识别章节，按段落与句子边界切分 TXT |
| `src/inference/mod.rs` | 按原文顺序提取计划与到达事件 |
| `src/inference/rules/mod.rs` | 移动词、意图词、否定与回忆过滤、地点匹配 |
| `src/parser/mod.rs` | 按段应用事件，维护当前目标、足迹索引和原句证据 |
| `src/ffi/mod.rs` | 实现 `pw_parse` 与 `pw_free`，管理跨语言字符串 |
| `python/` | 预留 `worker/`、`training/`、`export/` 三个可选模块 |
| `src/main.rs` | 独立解析命令 |
| `app/lib/book.dart` | 后台解析、文件校验、进度目录和地点索引 |
| `app/lib/main.dart` | 阅读器、进度控制、足迹跳转、窄屏布局 |
| `app/lib/atlas.dart` | 像素资源、人物动画和路线绘制 |
| `app/windows/runner/` | Windows 文件选择与置顶窗口 |
| `app/android/app/` | Android 文档选择、内部存储和原生库打包 |

Rust 使用单个 crate。调用方继续使用 `pagewalker_core::parse`。新增移动词可以直接修改 `inference/rules`，切分策略和回放状态分别由 `text` 和 `parser` 维护。

Python 目录目前只包含包入口。计划将 Windows 可选推理进程放在 `worker/`，通过 UTF-8 JSON Lines 与 Rust 交换候选事件，由 Rust 校验后更新阅读状态。`training/` 用于离线训练与评测，`export/` 用于模型导出与结果校验。当前 Windows 和 Android 构建均无需安装 Python。

Rust 输出的 `pages[].visit` 是截至该段最后一次到访在 `stops` 中的索引。未定位时为 null。每个到访含地点、从 0 开始的段落编号和原句。计划目的地单独保存在 `pages[].goal` 中。Dart 在后台 isolate 中复制 JSON，并用 `pw_free` 释放 Rust 返回的缓冲区。
