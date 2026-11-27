# 一刻 · MOMENT

一刻是一款支持单次倒计时和多阶段循环的定时器。用它可以随手设一个厨房计时，也可以把「专注 → 休息」或一整套训练保存下来，下次直接开始。支持 Android、iPhone 和 iPad，并提供 Web 预览。无需账号，没有广告，计时记录和设置保存在本机。

## 使用场景

| 场景 | 怎么用 |
| --- | --- |
| 做饭、泡茶、午休 | 打开「单次计时」，选 3 分钟泡茶、10 分钟煮面，或用滚轮设置自己的时长。 |
| 学习、写作、专注办公 | 打开内置「番茄专注」，按专注 25 分钟、休息 5 分钟的节奏循环。实际用时可在「记录」里回看。 |
| HIIT、拉伸和间歇训练 | 从内置「轻量 HIIT」或「睡前舒展」开始，例如开合跳 40 秒、休息 20 秒再进入下一项。也可以自定义动作、休息和轮数。 |

## 界面预览

| 单次计时 | 分组训练 | 计时记录 |
| :---: | :---: | :---: |
| <img src="docs/screenshots/single-timer.png" width="240" alt="单次计时：倒计时圆环、开始按钮和六个快捷时长"> | <img src="docs/screenshots/group-timer.png" width="240" alt="轻量 HIIT 运行中：当前轮次、开合跳倒计时、暂停和跳过按钮"> | <img src="docs/screenshots/history.png" width="240" alt="计时记录：今日累计、完成次数、日期筛选和示例记录"> |

截图来自手机尺寸的 Web 预览，记录为演示数据。

## 主要功能

- **单次倒计时**：支持 1 秒到 23 小时 59 分 59 秒，提供六个快捷时长，也可以用滚轮自定义。圆环显示计时进度，支持暂停、继续、提前结束和再次开始。
- **多阶段循环**：为每个阶段分别设置计时和休息，整组支持循环 1–12 轮。可复制分组、拖动调整分组和阶段的顺序；运行时可查看轮次、暂停或跳过当前阶段。
- **计时与提醒**：切回应用时按实际经过的时间校准进度，重启后可恢复会话。移动端支持本地通知、结束铃声和振动；可开启计时常亮与前台最后 10 秒提示。
- **记录与设置**：保留最近使用的时长和最多 500 条计时记录，可查看今日累计与完成次数，按今天或本周筛选，也可从记录再次开始计时。
- **外观与布局**：支持跟随系统、浅色和深色模式，内置五种主题色。平板宽屏可并排显示倒计时和阶段进程。

## 运行

所有语言环境使用 `.mise.toml` 管理。项目不需要中间件，也无需 Docker。

```sh
mise trust
mise install
mise exec -- flutter pub get
mise exec -- flutter devices
mise exec -- flutter run -d <设备 ID>
```

本机浏览器预览：

```sh
mise exec -- flutter build web --release
mise exec -- python tools/serve_preview.py --port 8877
```

打开 `http://127.0.0.1:8877`。也可加 `--background` 在后台启动；
后台进程号由命令输出，日志在 `build/preview.log`。

## 验证与构建

```sh
mise exec -- flutter analyze
mise exec -- flutter test
mise exec -- flutter build apk --debug
mise exec -- flutter build appbundle --release
mise exec -- flutter build ios --no-codesign
```

浏览器交互测试与截图：

```sh
mise exec -- npm --prefix tools install
mise exec -- npx --prefix tools playwright install chromium
mise exec -- node tools/verify_web.cjs
mise exec -- node tools/verify_themes.cjs
mise exec -- node tools/capture_web.cjs
```

先启动上面的预览服务。已有 Chromium 时可通过 `CHROMIUM_PATH` 指定可执行文件。
实际检查结果和未完成的平台验证见 [验证记录](docs/VERIFICATION.md)。

正式发布前需配置自己的 Android 签名、Apple 开发者团队、Bundle ID，
并在真机上验证锁屏提醒、静音模式与省电策略。当前 Android release
仍使用 Flutter 模板的调试签名，不是可直接上传商店的签名配置。

## 结构

| 文件 | 职责 |
| --- | --- |
| `lib/models.dart` | 分组、阶段、计时状态机、时间格式与序列化 |
| `lib/controller.dart` | 会话控制、历史统计原始数据、本地持久化 |
| `lib/platform_services.dart` | 通知、权限、提示音与屏幕常亮 |
| `lib/app.dart` | 导航与单次、分组、记录、设置页面 |
| `lib/plan_editor.dart` | 分组编辑与阶段排序 |
| `lib/duration_picker.dart` | 时、分、秒滚轮 |
| `lib/timer_widgets.dart` | 倒计时表盘、分组条目、阶段进程 |
| `lib/theme_preferences.dart` | 明暗模式与五种主题色的偏好定义 |
| `lib/theme_palette.dart` | 浅深配色、渐变与主题颜色扩展 |
| `lib/theme_settings.dart` | 手机与 Pad 自适应主题设置页 |
| `docs/PRODUCT.md` | 补全后的产品规则与验收范围 |

## 平台边界

- Web 是功能预览，不承诺浏览器关闭或锁屏后的系统提醒。声音也受浏览器自动播放策略影响。
- Android 首次计时申请通知权限；需要准确的后台提醒时，在「设置 → 系统提醒权限」授权精确定时。省电、强制停止、勿扰模式仍可能影响提醒。
- 前台直接播放预加载音效，进入后台后预排系统通知，避免前台与通知重复响铃。
- 最后 10 秒嘀嗒声在应用前台运行时逐秒播放，受提示音总开关控制；后台只保留阶段与结束通知，不承诺锁屏逐秒响声。
- 结束振动独立于操作振动；Android 使用约 2 秒的分段波形，iOS 使用分段触感回退。Android 可选系统闹钟铃声；其他平台使用三种内置音效。
- 提醒异常只在设置页展示状态，可主动重试，不在每次开始时重复弹出。
- iOS 不绕过静音或专注模式。使用普通本地通知，不申请后台持续执行权限。
- 长分组最多预排 59 个阶段切换提醒与 1 个最终完成提醒；前台切换阶段或重新打开后会刷新后续提醒。长时间后台时，超出窗口的中间阶段不会逐个提醒，但最终完成提醒仍会预排。
- 修改系统时间会影响墙上时钟计时。后台运行期间不依赖持续执行的 Dart ticker。
- 数据保存在设备本地；清除应用数据或卸载会丢失记录，不提供云同步。

## 素材

字体为 Inter、Noto Sans SC，授权文件在 `assets/fonts/`。
应用图标及提示音由 `tools/generate_assets.py` 生成，图标操作使用
`lucide_icons_flutter`。没有使用草图中的图片作为界面贴图。
