# 一刻 · MOMENT

以 Flutter 实现的本地优先定时器，面向 Android 手机、iPhone 与 Pad，
附带同一份 Flutter 代码编译的 Web 预览。没有后端、账号、广告和数据采集。

## 已实现

- 单次计时：1 秒至 23:59:59、三列滚轮、自定义时长、六个快捷预设。
- 分组训练：增删改查、复制、分组和阶段均支持拖动排序、每阶段计时与休息、1–12 轮循环。
- 运行状态：开始、暂停、继续、提前结束、跳过阶段、完成后再次开始。
- 后台恢复：以真实经过时间校准，可跨越多个阶段；重启后恢复会话。
- 本地数据：最近时长、最多 500 条历史、今日统计、日期筛选、偏好持久化。
- 原生能力：系统本地通知、Android 精确定时权限、触感反馈、计时时屏幕常亮。
- 自适应布局：窄屏底部导航，宽屏侧栏，Pad 并排显示倒计时与阶段进程。
- 离线中文字体、Lucide 图标、应用图标与原创结束提示音。
- 圆环右下角直接开始，渐变进度与追光，按显示帧更新圆环。
- 三种可试听结束铃声，Android 系统铃声选择，独立结束振动与最后 10 秒提示。
- 主题设置：跟随系统、浅色、深色，搭配松石绿、晴空蓝、玫瑰红、鸢尾紫、琥珀金五种色彩；即时生效并自动保存。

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
实际检查结果和未完成的平台验证见 `docs/VERIFICATION.md`。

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
