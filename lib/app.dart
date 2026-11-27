import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'alert_tone.dart';
import 'controller.dart';
import 'design.dart';
import 'duration_picker.dart';
import 'models.dart';
import 'plan_editor.dart';
import 'plan_order.dart';
import 'platform_services.dart';
import 'timer_widgets.dart';
import 'theme_preferences.dart';
import 'theme_settings.dart';

const _appVersion = String.fromEnvironment(
  'FLUTTER_BUILD_NAME',
  defaultValue: '1.2.2',
);

class MomentApp extends StatefulWidget {
  const MomentApp({required this.controller, this.services, super.key});
  final AppController controller;
  final PlatformServices? services;

  @override
  State<MomentApp> createState() => _MomentAppState();
}

class _MomentAppState extends State<MomentApp> {
  late AppearanceMode _appearance = widget.controller.appearance;
  late ThemeAccent _accent = widget.controller.themeAccent;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_refreshTheme);
  }

  @override
  void didUpdateWidget(MomentApp oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_refreshTheme);
      widget.controller.addListener(_refreshTheme);
      _appearance = widget.controller.appearance;
      _accent = widget.controller.themeAccent;
    }
  }

  void _refreshTheme() {
    final controller = widget.controller;
    if (_appearance == controller.appearance &&
        _accent == controller.themeAccent) {
      return;
    }
    setState(() {
      _appearance = controller.appearance;
      _accent = controller.themeAccent;
    });
  }

  @override
  void dispose() {
    widget.controller.removeListener(_refreshTheme);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: '一刻 · 定时器',
    debugShowCheckedModeBanner: false,
    theme: appTheme(accent: _accent),
    darkTheme: appTheme(accent: _accent, brightness: Brightness.dark),
    themeMode: switch (_appearance) {
      AppearanceMode.system => ThemeMode.system,
      AppearanceMode.light => ThemeMode.light,
      AppearanceMode.dark => ThemeMode.dark,
    },
    builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
      value: systemBars(context.colors),
      child: child!,
    ),
    locale: const Locale('zh', 'CN'),
    supportedLocales: const [Locale('zh', 'CN'), Locale('en')],
    localizationsDelegates: GlobalMaterialLocalizations.delegates,
    home: MomentHome(controller: widget.controller, services: widget.services),
  );
}

class MomentHome extends StatefulWidget {
  const MomentHome({required this.controller, this.services, super.key});
  final AppController controller;
  final PlatformServices? services;

  @override
  State<MomentHome> createState() => _MomentHomeState();
}

class _MomentHomeState extends State<MomentHome> with WidgetsBindingObserver {
  int _page = 0;
  int _mode = 0;
  int _historyFilter = 0;
  AppController get c => widget.controller;
  bool get _compactControls {
    final size = MediaQuery.sizeOf(context);
    return size.height < 720 && size.width < 800;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    c.addListener(_refresh);
    widget.services?.addListener(_refresh);
    c.onSessionChanged = () async {
      await widget.services?.synchronize(c);
    };
    c.onPhaseChanged = () => widget.services?.feedback(c);
    c.onCountdownTick = (seconds) => widget.services?.countdownTick(c, seconds);
    unawaited(widget.services?.synchronize(c));
  }

  void _refresh() {
    if (mounted) setState(() {});
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // Inactive also covers system permission sheets; only hidden/paused means
    // the timer has actually moved into the background.
    if (state == AppLifecycleState.inactive) return;
    widget.services?.foreground = state == AppLifecycleState.resumed;
    c.tick();
    unawaited(c.save());
    unawaited(widget.services?.synchronize(c));
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    c.removeListener(_refresh);
    widget.services?.removeListener(_refresh);
    c.onSessionChanged = null;
    c.onPhaseChanged = null;
    c.onCountdownTick = null;
    unawaited(widget.services?.stopAlerts());
    super.dispose();
  }

  void _message(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<void> _start({TimerPlan? plan, int? seconds}) async {
    if (c.session != null && !c.session!.completed) {
      final confirmed = await confirmAction(
        context,
        title: '切换到新的计时？',
        message: '当前计时将结束，已用时间会保存在记录中。',
        confirm: '结束并开始',
      );
      if (!confirmed) return;
      await c.stop();
    }
    if (c.vibration) unawaited(HapticFeedback.lightImpact());
    setState(() => _page = 0);
    if (plan != null) {
      await c.startPlan(plan);
    } else {
      await c.startSingle(seconds);
    }
  }

  Future<void> _editPlan([TimerPlan? plan]) async {
    final result = await Navigator.push<TimerPlan>(
      context,
      MaterialPageRoute(builder: (_) => PlanEditor(plan: plan)),
    );
    if (result == null) return;
    await c.savePlan(result);
    if (mounted) _message('分组已保存');
  }

  Future<void> _deletePlan(TimerPlan plan) async {
    if (await confirmAction(
      context,
      title: '删除「${plan.name}」？',
      message: '历史记录不会被删除，正在进行的计时也不受影响。',
      confirm: '删除分组',
      destructive: true,
    )) {
      await c.deletePlan(plan.id);
    }
  }

  Future<void> _duplicatePlan(TimerPlan plan) async {
    await c.savePlan(
      TimerPlan(
        id: DateTime.now().microsecondsSinceEpoch.toString(),
        name:
            '${plan.name.length > 20 ? plan.name.substring(0, 20) : plan.name} 副本',
        steps: List.of(plan.steps),
        rounds: plan.rounds,
        color: plan.color,
      ),
    );
    if (mounted) _message('已复制分组');
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final wide = constraints.maxWidth >= 800;
      return Scaffold(
        body: SafeArea(
          bottom: false,
          child: Row(
            children: [
              if (wide) _rail(),
              Expanded(
                child: Column(
                  children: [
                    Expanded(
                      child: Align(
                        alignment: Alignment.topCenter,
                        child: ConstrainedBox(
                          constraints: const BoxConstraints(maxWidth: 1240),
                          child: ListView(
                            key: _page == 0 && c.session != null
                                ? ValueKey(c.session!.id)
                                : PageStorageKey('page-$_page-mode-$_mode'),
                            padding: EdgeInsets.fromLTRB(
                              wide ? 40 : 24,
                              wide ? 32 : 20,
                              wide ? 40 : 24,
                              32,
                            ),
                            children: [
                              if (_page != 0 || wide) ...[
                                _header(wide),
                                const SizedBox(height: 26),
                              ],
                              if (c.storageError != null)
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 16),
                                  child: Text(
                                    c.storageError!,
                                    style: TextStyle(color: context.colors.red),
                                  ),
                                ),
                              if (_page == 0) _timerPage(wide),
                              if (_page == 1) _historyPage(),
                              if (_page == 2) _settingsPage(),
                            ],
                          ),
                        ),
                      ),
                    ),
                    if (_page != 0 &&
                        c.session != null &&
                        !c.session!.completed)
                      _miniTimer(),
                  ],
                ),
              ),
            ],
          ),
        ),
        bottomNavigationBar: wide ? null : _bottomNav(),
      );
    },
  );

  Widget _header(bool wide) {
    final now = DateTime.now();
    final weekday = ['一', '二', '三', '四', '五', '六', '日'][now.weekday - 1];
    return Row(
      children: [
        if (_page == 0 && !wide) ...[
          const IconTile(LucideIcons.hourglass, size: 36),
          const SizedBox(width: 10),
        ],
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                ['一刻', '计时记录', '偏好设置'][_page],
                style: const TextStyle(
                  fontSize: 26,
                  fontWeight: FontWeight.w600,
                ),
              ),
              if (wide || _page != 0) ...[
                const SizedBox(height: 5),
                Text(
                  '${now.month} 月 ${now.day} 日，星期$weekday',
                  style: TextStyle(color: context.colors.muted, fontSize: 12),
                ),
              ],
            ],
          ),
        ),
        if (_page == 0) _soundToggle(),
        if (_page == 1 && c.history.isNotEmpty)
          IconButton(
            tooltip: '清空记录',
            onPressed: () async {
              if (await confirmAction(
                context,
                title: '清空全部记录？',
                message: '此操作无法撤销，分组和偏好设置不受影响。',
                confirm: '清空记录',
                destructive: true,
              )) {
                await c.clearHistory();
              }
            },
            icon: Icon(
              LucideIcons.trash2,
              size: 20,
              color: context.colors.muted,
            ),
          ),
      ],
    );
  }

  Widget _rail() => Container(
    width: 104,
    decoration: BoxDecoration(
      color: context.colors.surface,
      border: Border(right: BorderSide(color: context.colors.line)),
    ),
    child: Column(
      children: [
        const SizedBox(height: 32),
        const IconTile(LucideIcons.hourglass, size: 40),
        const SizedBox(height: 9),
        const Text('一刻', style: TextStyle(fontWeight: FontWeight.w600)),
        const SizedBox(height: 52),
        ...List.generate(3, (i) => _navItem(i, vertical: true)),
        const Spacer(),
        Text(
          'M O M E N T',
          style: TextStyle(color: context.colors.muted, fontSize: 9),
        ),
        const SizedBox(height: 28),
      ],
    ),
  );

  Widget _bottomNav() => Container(
    decoration: BoxDecoration(
      color: context.colors.surface,
      border: Border(top: BorderSide(color: context.colors.line)),
    ),
    child: SafeArea(
      top: false,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_compactControls && _page == 0 && c.session != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 12, 24, 12),
              child: c.session!.completed
                  ? _restartButton(c.session!)
                  : _runningControls(c.session!),
            ),
          SizedBox(
            height: 72,
            child: Row(
              children: List.generate(3, (i) => Expanded(child: _navItem(i))),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _navItem(int i, {bool vertical = false}) {
    final selected = i == _page;
    return Padding(
      padding: EdgeInsets.symmetric(vertical: vertical ? 8 : 0),
      child: Semantics(
        selected: selected,
        button: true,
        child: InkWell(
          key: Key('nav-$i'),
          onTap: () => setState(() => _page = i),
          borderRadius: BorderRadius.circular(8),
          child: SizedBox(
            width: vertical ? 76 : null,
            height: 64,
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Container(
                  width: 52,
                  height: 30,
                  decoration: BoxDecoration(
                    color: selected ? context.colors.soft : Colors.transparent,
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Icon(
                    [
                      LucideIcons.timer,
                      LucideIcons.chartNoAxesColumnIncreasing,
                      LucideIcons.settings2,
                    ][i],
                    size: 21,
                    color: selected
                        ? context.colors.primary
                        : context.colors.muted,
                  ),
                ),
                const SizedBox(height: 5),
                Text(
                  ['计时', '记录', '设置'][i],
                  style: TextStyle(
                    color: selected
                        ? context.colors.primary
                        : context.colors.muted,
                    fontSize: 11,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _timerPage(bool wide) {
    if (c.session != null) return _activeTimer();
    return Column(
      children: [
        Row(
          children: [
            Expanded(
              child: Align(
                alignment: wide ? Alignment.centerLeft : Alignment.center,
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 420),
                  child: _segmented(
                    ['单次计时', '分组训练'],
                    _mode,
                    (v) => setState(() => _mode = v),
                    icons: [LucideIcons.timer, LucideIcons.layers2],
                  ),
                ),
              ),
            ),
            if (!wide) ...[const SizedBox(width: 6), _soundToggle()],
          ],
        ),
        const SizedBox(height: 20),
        if (_mode == 0) _singlePage() else _groupsPage(),
      ],
    );
  }

  Widget _singlePage() => LayoutBuilder(
    builder: (context, constraints) {
      final split = constraints.maxWidth >= 740;
      final timer = ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Column(
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: split ? 380 : 330),
              child: TimerDial(
                seconds: c.selectedSeconds,
                action: _startButton(),
                onEdit: () async {
                  final seconds = await pickDuration(
                    context,
                    seconds: c.selectedSeconds,
                  );
                  if (seconds != null) await c.selectDuration(seconds);
                },
              ),
            ),
            const SizedBox(height: 18),
            SectionHeading(
              '快捷时长',
              trailing: Icon(
                LucideIcons.zap,
                size: 15,
                color: context.colors.muted,
              ),
            ),
            _presets(),
            const SizedBox(height: 14),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: 16,
              runSpacing: 8,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      LucideIcons.bell,
                      size: 13,
                      color: context.colors.muted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      c.sound ? '到时响铃' : '静音提醒',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.colors.muted,
                      ),
                    ),
                  ],
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      LucideIcons.sun,
                      size: 13,
                      color: context.colors.muted,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      c.keepAwake ? '屏幕常亮' : '跟随系统锁屏',
                      style: TextStyle(
                        fontSize: 12,
                        color: context.colors.muted,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      );
      final recent = _recentSection();
      if (split) {
        return Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Align(alignment: Alignment.topCenter, child: timer),
            ),
            const SizedBox(width: 56),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 24),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    recent,
                    const SizedBox(height: 36),
                    SectionHeading(
                      '常用分组',
                      trailing: TextButton(
                        onPressed: () => setState(() => _mode = 1),
                        child: const Text('全部'),
                      ),
                    ),
                    if (c.plans.isNotEmpty) _planCard(c.plans.first),
                    if (c.plans.isEmpty)
                      OutlinedButton.icon(
                        onPressed: () => _editPlan(),
                        icon: const Icon(LucideIcons.plus, size: 18),
                        label: const Text('新建分组'),
                      ),
                  ],
                ),
              ),
            ),
          ],
        );
      }
      return Column(
        children: [
          Center(child: timer),
          const SizedBox(height: 36),
          recent,
        ],
      );
    },
  );

  Widget _presets() => LayoutBuilder(
    builder: (context, constraints) {
      final width = (constraints.maxWidth - 16) / 3;
      return Wrap(
        spacing: 8,
        runSpacing: 8,
        children: [1, 3, 5, 10, 15, 30].map((minutes) {
          final selected = c.selectedSeconds == minutes * 60;
          return SizedBox(
            width: width,
            height: 44,
            child: OutlinedButton(
              key: Key('preset-$minutes'),
              onPressed: () => c.selectDuration(minutes * 60),
              style: OutlinedButton.styleFrom(
                padding: EdgeInsets.zero,
                backgroundColor: selected
                    ? context.colors.soft
                    : context.colors.surface,
                foregroundColor: selected
                    ? context.colors.primary
                    : context.colors.ink,
                side: BorderSide(
                  color: selected
                      ? context.colors.primary
                      : context.colors.line,
                ),
              ),
              child: Text(
                '$minutes 分钟',
                style: TextStyle(
                  fontSize: 14,
                  fontWeight: selected ? FontWeight.w600 : FontWeight.w400,
                ),
              ),
            ),
          );
        }).toList(),
      );
    },
  );

  Widget _recentSection() => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      SectionHeading(
        '最近使用',
        trailing: IconButton(
          tooltip: '查看记录',
          onPressed: () => setState(() => _page = 1),
          icon: Icon(
            LucideIcons.arrowUpRight,
            size: 18,
            color: context.colors.muted,
          ),
          visualDensity: VisualDensity.compact,
        ),
      ),
      if (c.recentDurations.isEmpty && c.history.isEmpty)
        Padding(
          padding: EdgeInsets.symmetric(vertical: 20),
          child: Row(
            children: [
              Icon(LucideIcons.history, size: 20, color: context.colors.muted),
              SizedBox(width: 12),
              Text(
                '还没有计时记录',
                style: TextStyle(color: context.colors.muted, fontSize: 13),
              ),
            ],
          ),
        ),
      ...c.recentDurations
          .take(3)
          .map(
            (seconds) => _recentRow(
              durationLabel(seconds),
              '单次计时',
              LucideIcons.timer,
              () => _start(seconds: seconds),
            ),
          ),
      ...c.history
          .where((r) => r.plan != null)
          .take(1)
          .map(
            (record) => _recentRow(
              record.name,
              '${record.plan!.rounds} 轮 · ${shortDuration(record.targetSeconds)}',
              LucideIcons.layers2,
              () => _start(plan: record.plan),
            ),
          ),
    ],
  );

  Widget _recentRow(
    String title,
    String subtitle,
    IconData icon,
    VoidCallback onStart,
  ) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Row(
      children: [
        IconTile(icon, size: 40),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: const TextStyle(fontWeight: FontWeight.w500)),
              const SizedBox(height: 4),
              Text(
                subtitle,
                style: TextStyle(color: context.colors.muted, fontSize: 12),
              ),
            ],
          ),
        ),
        IconButton(
          tooltip: '开始$title',
          onPressed: onStart,
          icon: Icon(LucideIcons.play, size: 18, color: context.colors.primary),
        ),
      ],
    ),
  );

  Widget _groupsPage() {
    final plans = c.plans;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const SizedBox(height: 8),
        SectionHeading(
          '我的分组',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              if (plans.length > 1)
                TextButton.icon(
                  key: const Key('sort-plans'),
                  onPressed: () => Navigator.push<void>(
                    context,
                    MaterialPageRoute(
                      builder: (_) => PlanOrderPage(controller: c),
                    ),
                  ),
                  icon: const Icon(LucideIcons.arrowDownUp, size: 17),
                  label: const Text('排序'),
                ),
              TextButton.icon(
                key: const Key('new-plan'),
                onPressed: () => _editPlan(),
                icon: const Icon(LucideIcons.plus, size: 17),
                label: const Text('新建'),
              ),
            ],
          ),
        ),
        if (plans.isEmpty)
          QuietEmpty(
            title: '还没有分组',
            icon: LucideIcons.layers2,
            action: OutlinedButton.icon(
              onPressed: () => _editPlan(),
              icon: const Icon(LucideIcons.plus, size: 18),
              label: const Text('新建分组'),
            ),
          )
        else
          LayoutBuilder(
            builder: (context, constraints) {
              final columns = constraints.maxWidth >= 1060
                  ? 3
                  : constraints.maxWidth >= 650
                  ? 2
                  : 1;
              return Wrap(
                spacing: 16,
                runSpacing: 16,
                children: plans
                    .map(
                      (plan) => SizedBox(
                        width:
                            (constraints.maxWidth - 16 * (columns - 1)) /
                            columns,
                        child: _planCard(plan),
                      ),
                    )
                    .toList(),
              );
            },
          ),
      ],
    );
  }

  Widget _planCard(TimerPlan plan) => PlanCard(
    plan: plan,
    onStart: () => _start(plan: plan),
    onEdit: () => _editPlan(plan),
    onDuplicate: () => _duplicatePlan(plan),
    onDelete: () => _deletePlan(plan),
  );

  Widget _activeTimer() {
    final s = c.session!;
    final complete = s.completed;
    final size = MediaQuery.sizeOf(context);
    final padding = MediaQuery.paddingOf(context);
    final usableHeight = size.height - padding.vertical;
    final showNext = s.plan != null && !complete && size.width < 800;
    final shortGroup = showNext && usableHeight < 740;
    // Leave room for the stage preview and fixed controls on short phones.
    final dialWidth = shortGroup
        ? (usableHeight - 356).clamp(152.0, 380.0).toDouble()
        : 380.0;
    final estimated = DateTime.now().add(
      Duration(milliseconds: s.totalRemainingMs),
    );
    final panel = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 450),
      child: Column(
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                s.plan == null ? LucideIcons.timer : LucideIcons.layers2,
                size: 16,
                color: context.colors.primary,
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  s.name,
                  maxLines: shortGroup ? 1 : null,
                  overflow: shortGroup ? TextOverflow.ellipsis : null,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  textAlign: TextAlign.center,
                ),
              ),
              if (size.width < 800) _soundToggle(),
            ],
          ),
          SizedBox(height: shortGroup ? 4 : 14),
          if (s.plan != null && !complete)
            Text(
              '第 ${s.current.round} / ${s.plan!.rounds} 轮',
              style: TextStyle(color: context.colors.muted, fontSize: 13),
            ),
          SizedBox(height: shortGroup ? 8 : 18),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: dialWidth),
            child: TimerDial(
              seconds: s.remainingSeconds,
              label: s.current.name,
              progress: s.phaseProgress,
              running: s.running,
              phaseEndsAt: s.lastTickAt.add(
                Duration(milliseconds: s.remainingMs),
              ),
              phaseDurationMs: s.current.seconds * 1000,
              paused: s.status == SessionStatus.paused,
              rest: s.current.isRest,
              completed: complete,
              footer: Text(
                complete
                    ? '累计 ${durationLabel(s.elapsedMs ~/ 1000)}'
                    : s.running
                    ? '${estimated.hour.toString().padLeft(2, '0')}:${estimated.minute.toString().padLeft(2, '0')} 结束'
                    : '时间，稍作停留',
                style: TextStyle(color: context.colors.muted, fontSize: 12),
                textAlign: TextAlign.center,
              ),
            ),
          ),
          if (showNext) ...[
            SizedBox(height: shortGroup ? 8 : 12),
            NextStagePreview(session: s),
            if (!_compactControls) const SizedBox(height: 12),
          ] else
            const SizedBox(height: 30),
          if (complete) ...[
            if (!_compactControls) _restartButton(s),
            const SizedBox(height: 12),
            TextButton(
              onPressed: c.dismissCompletion,
              child: const Text('返回计时'),
            ),
          ] else ...[
            if (!_compactControls) _runningControls(s),
            const SizedBox(height: 18),
            Text(
              s.plan == null
                  ? '总时长 ${durationLabel(s.totalSeconds)}'
                  : '全部剩余 ${durationLabel((s.totalRemainingMs / 1000).ceil())}',
              style: TextStyle(color: context.colors.muted, fontSize: 12),
            ),
          ],
        ],
      ),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        final split =
            constraints.maxWidth >= 740 && s.plan != null && !complete;
        if (split) {
          return Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(child: Center(child: panel)),
                const SizedBox(width: 56),
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.only(top: 18),
                    child: StageTimeline(session: s),
                  ),
                ),
              ],
            ),
          );
        }
        return Column(
          children: [
            if (!shortGroup) const SizedBox(height: 16),
            Center(child: panel),
            if (s.plan != null && !complete) ...[
              const SizedBox(height: 40),
              StageTimeline(session: s),
            ],
          ],
        );
      },
    );
  }

  Widget _soundToggle() => IconButton(
    key: const Key('sound-toggle'),
    tooltip: c.sound ? '关闭提示音' : '开启提示音',
    onPressed: () async {
      if (c.sound) await widget.services?.stopAlerts();
      await c.updateSettings(sound: !c.sound);
    },
    icon: Icon(
      c.sound ? LucideIcons.volume2 : LucideIcons.volumeX,
      size: 21,
      color: context.colors.muted,
    ),
  );

  Widget _startButton() => IconButton.filled(
    key: const Key('start-single'),
    tooltip: '开始计时',
    onPressed: () => _start(),
    icon: const Icon(LucideIcons.play, size: 27),
    style: IconButton.styleFrom(
      fixedSize: const Size(64, 64),
      backgroundColor: context.colors.primary,
      foregroundColor: context.colors.onPrimary,
      elevation: 3,
      shadowColor: context.colors.primary.withValues(alpha: .18),
    ),
  );

  Widget _restartButton(TimerSession s) => SizedBox(
    width: double.infinity,
    child: FilledButton.icon(
      key: const Key('restart-timer'),
      onPressed: () =>
          _start(plan: s.plan, seconds: s.plan == null ? s.totalSeconds : null),
      icon: const Icon(LucideIcons.rotateCcw, size: 18),
      label: const Text('再来一次'),
    ),
  );

  Widget _runningControls(TimerSession s) => Row(
    children: [
      SizedBox(
        height: 56,
        width: 56,
        child: OutlinedButton(
          key: const Key('stop-timer'),
          onPressed: () async {
            if (await confirmAction(
              context,
              title: '结束本次计时？',
              message: '已用时间会保存在记录中。',
              confirm: '结束计时',
              destructive: true,
            )) {
              await c.stop();
            }
          },
          style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
          child: Tooltip(
            message: '结束计时',
            child: Icon(
              LucideIcons.square,
              size: 18,
              color: context.colors.muted,
            ),
          ),
        ),
      ),
      const SizedBox(width: 12),
      Expanded(
        child: FilledButton.icon(
          key: const Key('pause-timer'),
          onPressed: c.togglePause,
          style: FilledButton.styleFrom(
            minimumSize: const Size(48, 56),
            backgroundColor: s.running
                ? context.colors.action
                : context.colors.primary,
            foregroundColor: s.running
                ? context.colors.onAction
                : context.colors.onPrimary,
          ),
          icon: Icon(
            s.running ? LucideIcons.pause : LucideIcons.play,
            size: 19,
          ),
          label: Text(s.running ? '暂停' : '继续计时'),
        ),
      ),
      if (s.plan != null) ...[
        const SizedBox(width: 12),
        SizedBox(
          height: 56,
          width: 56,
          child: OutlinedButton(
            key: const Key('skip-phase'),
            onPressed: c.skipPhase,
            style: OutlinedButton.styleFrom(padding: EdgeInsets.zero),
            child: Tooltip(
              message: '跳过当前阶段',
              child: Icon(
                LucideIcons.skipForward,
                size: 19,
                color: context.colors.muted,
              ),
            ),
          ),
        ),
      ],
    ],
  );

  Widget _miniTimer() {
    final s = c.session!;
    return Material(
      color: context.colors.soft,
      child: InkWell(
        onTap: () => setState(() => _page = 0),
        child: Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 12, 10),
          child: Row(
            children: [
              Icon(LucideIcons.timer, size: 20, color: context.colors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  '${s.name} · ${clockTime(s.remainingSeconds)}',
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    color: context.colors.primary,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              IconButton(
                onPressed: c.togglePause,
                tooltip: s.running ? '暂停' : '继续',
                icon: Icon(
                  s.running ? LucideIcons.pause : LucideIcons.play,
                  color: context.colors.primary,
                  size: 19,
                ),
              ),
              Icon(
                LucideIcons.chevronUp,
                size: 18,
                color: context.colors.primary,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _historyPage() {
    final today = DateUtils.dateOnly(DateTime.now());
    final weekStart = today.subtract(Duration(days: today.weekday - 1));
    final todayRecords = c.history.where(
      (r) => DateUtils.dateOnly(r.endedAt) == today,
    );
    final seconds = todayRecords.fold(0, (sum, r) => sum + r.elapsedSeconds);
    final showSeconds = seconds < 60;
    final finishedCount = todayRecords.where((r) => r.finished).length;
    final records = c.history.where((r) {
      if (_historyFilter == 1) return DateUtils.dateOnly(r.endedAt) == today;
      if (_historyFilter == 2) return !r.endedAt.isBefore(weekStart);
      return true;
    }).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(vertical: 24),
          decoration: BoxDecoration(
            border: Border(
              top: BorderSide(color: context.colors.line),
              bottom: BorderSide(color: context.colors.line),
            ),
          ),
          child: Row(
            children: [
              Expanded(
                child: _stat(
                  '今日累计',
                  '${showSeconds ? seconds : seconds ~/ 60}',
                  showSeconds ? '秒' : '分钟',
                  valueColor: showSeconds && seconds > 0
                      ? context.colors.primary
                      : null,
                ),
              ),
              const SizedBox(width: 20),
              Expanded(child: _stat('完成计时', '$finishedCount', '次')),
            ],
          ),
        ),
        const SizedBox(height: 28),
        Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 420),
            child: _segmented(
              ['全部记录', '今天', '本周'],
              _historyFilter,
              (v) => setState(() => _historyFilter = v),
            ),
          ),
        ),
        const SizedBox(height: 24),
        if (records.isEmpty)
          const QuietEmpty(
            title: '这一页，等待你的第一刻',
            icon: LucideIcons.chartNoAxesColumnIncreasing,
          ),
        ...List.generate(records.length, (i) {
          final record = records[i];
          final date = DateUtils.dateOnly(record.endedAt);
          final showDate =
              i == 0 || DateUtils.dateOnly(records[i - 1].endedAt) != date;
          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (showDate)
                Padding(
                  padding: const EdgeInsets.only(top: 12, bottom: 14),
                  child: Text(
                    date == today
                        ? '今天'
                        : '${date.year} 年 ${date.month} 月 ${date.day} 日',
                    style: TextStyle(fontSize: 13, color: context.colors.muted),
                  ),
                ),
              _historyRow(record),
            ],
          );
        }),
      ],
    );
  }

  Widget _stat(String label, String value, String unit, {Color? valueColor}) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: context.colors.muted, fontSize: 13),
          ),
          const SizedBox(height: 10),
          Text.rich(
            TextSpan(
              text: value,
              style: TextStyle(
                fontSize: 34,
                color: valueColor ?? context.colors.ink,
                fontWeight: FontWeight.w500,
              ),
              children: [
                TextSpan(
                  text: '  $unit',
                  style: TextStyle(
                    fontSize: 12,
                    color: valueColor ?? context.colors.muted,
                  ),
                ),
              ],
            ),
          ),
        ],
      );

  Widget _historyRow(SessionRecord record) => Container(
    padding: const EdgeInsets.symmetric(vertical: 16),
    decoration: BoxDecoration(
      border: Border(bottom: BorderSide(color: context.colors.line)),
    ),
    child: Row(
      children: [
        IconTile(
          record.plan == null ? LucideIcons.timer : LucideIcons.layers2,
          color: record.finished
              ? context.colors.primary
              : context.colors.muted,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                record.name,
                style: const TextStyle(fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 5),
              Text(
                '${record.endedAt.hour.toString().padLeft(2, '0')}:${record.endedAt.minute.toString().padLeft(2, '0')} · ${record.finished ? '已完成' : '提前结束'}',
                style: TextStyle(color: context.colors.muted, fontSize: 12),
              ),
            ],
          ),
        ),
        const SizedBox(width: 8),
        Text(
          shortDuration(record.elapsedSeconds),
          style: const TextStyle(fontSize: 13),
        ),
        const SizedBox(width: 5),
        IconButton(
          tooltip: '再次开始',
          onPressed: () => _start(
            plan: record.plan,
            seconds: record.plan == null ? record.targetSeconds : null,
          ),
          icon: Icon(
            LucideIcons.rotateCcw,
            color: context.colors.primary,
            size: 18,
          ),
        ),
      ],
    ),
  );

  Future<void> _chooseTone() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
      ),
      builder: (context) => StatefulBuilder(
        builder: (context, refresh) {
          Future<void> select(String id) async {
            await widget.services?.stopAlerts();
            await c.updateSettings(toneId: id);
            if (context.mounted) refresh(() {});
          }

          return SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SectionHeading(
                    '结束铃声',
                    trailing: IconButton(
                      tooltip: '关闭铃声选择',
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(LucideIcons.x, size: 20),
                    ),
                  ),
                  for (final tone in alertTones)
                    ListTile(
                      key: Key('tone-${tone.id}'),
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        c.toneId == tone.id
                            ? LucideIcons.circleCheck
                            : LucideIcons.circle,
                        color: c.toneId == tone.id
                            ? context.colors.primary
                            : context.colors.muted,
                        size: 21,
                      ),
                      title: Text(tone.name),
                      selected: c.toneId == tone.id,
                      onTap: () => select(tone.id),
                      trailing: IconButton(
                        tooltip: '试听${tone.name}',
                        icon: const Icon(LucideIcons.volume2, size: 20),
                        onPressed: () async {
                          await select(tone.id);
                          await widget.services?.previewTone(c);
                        },
                      ),
                    ),
                  if (widget.services?.supportsSystemTones == true) ...[
                    const Divider(),
                    ListTile(
                      key: const Key('tone-system'),
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        c.toneId == 'system'
                            ? LucideIcons.circleCheck
                            : LucideIcons.music2,
                        color: c.toneId == 'system'
                            ? context.colors.primary
                            : context.colors.muted,
                        size: 21,
                      ),
                      title: const Text('系统铃声'),
                      subtitle: c.toneId == 'system' ? Text(c.toneName) : null,
                      trailing: Icon(
                        LucideIcons.chevronRight,
                        size: 18,
                        color: context.colors.muted,
                      ),
                      onTap: () async {
                        try {
                          final tone = await widget.services?.chooseSystemTone(
                            c.systemToneUri,
                          );
                          if (tone == null) return;
                          await c.updateSettings(
                            toneId: 'system',
                            systemToneUri: tone['uri'],
                            systemToneName: tone['name'],
                          );
                          if (context.mounted) refresh(() {});
                        } on PlatformException {
                          if (mounted) _message('系统铃声选择器暂不可用，请使用内置铃声。');
                        }
                      },
                    ),
                    if (c.toneId == 'system')
                      Align(
                        alignment: Alignment.centerRight,
                        child: IconButton(
                          tooltip: '试听系统铃声',
                          onPressed: () => widget.services?.previewTone(c),
                          icon: const Icon(LucideIcons.volume2, size: 20),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
    await widget.services?.stopAlerts();
  }

  Widget _settingsPage() => Align(
    alignment: Alignment.topLeft,
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 680),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SectionHeading('声音与振动'),
          _setting(
            LucideIcons.volume2,
            '提示音',
            Switch.adaptive(
              key: const Key('setting-sound'),
              value: c.sound,
              onChanged: (v) async {
                if (!v) await widget.services?.stopAlerts();
                await c.updateSettings(sound: v);
              },
            ),
          ),
          _setting(
            LucideIcons.music2,
            '结束铃声',
            Icon(
              LucideIcons.chevronRight,
              size: 18,
              color: context.colors.muted,
            ),
            subtitle: c.toneName,
            onTap: _chooseTone,
          ),
          _setting(
            LucideIcons.audioLines,
            '最后 10 秒嘀嗒声',
            Switch.adaptive(
              key: const Key('setting-countdown'),
              value: c.countdownSound,
              onChanged: (v) => c.updateSettings(countdownSound: v),
            ),
            subtitle: widget.services?.supportsSystemTones == true
                ? '媒体音量'
                : null,
          ),
          _setting(
            LucideIcons.vibrate,
            '结束振动',
            Switch.adaptive(
              key: const Key('setting-finish-vibration'),
              value: c.finishVibration,
              onChanged: (v) => c.updateSettings(finishVibration: v),
            ),
          ),
          _setting(
            LucideIcons.vibrate,
            '操作与阶段振动',
            Switch.adaptive(
              value: c.vibration,
              onChanged: (v) => c.updateSettings(vibration: v),
            ),
          ),
          const SizedBox(height: 32),
          const SectionHeading('计时偏好'),
          _setting(
            LucideIcons.sun,
            '计时时屏幕常亮',
            Switch.adaptive(
              value: c.keepAwake,
              onChanged: (v) => c.updateSettings(keepAwake: v),
            ),
          ),
          const SizedBox(height: 32),
          const SectionHeading('外观'),
          _setting(
            LucideIcons.palette,
            '主题设置',
            Icon(
              LucideIcons.chevronRight,
              size: 18,
              color: context.colors.muted,
            ),
            subtitle: '${c.appearance.label} · ${c.themeAccent.label}',
            onTap: () => Navigator.push<void>(
              context,
              MaterialPageRoute(
                builder: (_) => ThemeSettingsPage(controller: c),
              ),
            ),
          ),
          const SizedBox(height: 32),
          const SectionHeading('提醒与数据'),
          _setting(
            LucideIcons.bellRing,
            '系统提醒权限',
            Icon(
              LucideIcons.chevronRight,
              size: 18,
              color: context.colors.muted,
            ),
            subtitle: widget.services?.notificationStatus ?? '应用内提醒',
            onTap: () async {
              if (kIsWeb) {
                _message('网页预览仅支持应用内提醒；锁屏提醒请使用 Android 或 iOS 版本。');
                return;
              }
              await widget.services?.requestPermissions(exact: true);
              await widget.services?.synchronize(c);
              if (mounted) _message(widget.services?.warning ?? '提醒权限已就绪');
            },
          ),
          _setting(
            LucideIcons.trash2,
            '清空计时记录',
            Icon(
              LucideIcons.chevronRight,
              size: 18,
              color: context.colors.muted,
            ),
            onTap: () async {
              if (c.history.isEmpty) {
                _message('还没有需要清理的记录');
                return;
              }
              if (await confirmAction(
                context,
                title: '清空全部记录？',
                message: '此操作无法撤销，分组和偏好设置不受影响。',
                confirm: '清空记录',
                destructive: true,
              )) {
                await c.clearHistory();
                if (mounted) _message('计时记录已清空');
              }
            },
          ),
          _setting(
            LucideIcons.fileText,
            '开源许可',
            Icon(
              LucideIcons.chevronRight,
              size: 18,
              color: context.colors.muted,
            ),
            onTap: () => showLicensePage(
              context: context,
              applicationName: '一刻',
              applicationVersion: _appVersion,
            ),
          ),
          const SizedBox(height: 40),
          const Divider(),
          const SizedBox(height: 28),
          Row(
            children: [
              IconTile(LucideIcons.hourglass, size: 40),
              SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('一刻', style: TextStyle(fontWeight: FontWeight.w600)),
                    SizedBox(height: 3),
                    Text(
                      'MOMENT  /  $_appVersion',
                      style: TextStyle(
                        color: context.colors.muted,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            '时间属于你，数据也一样。',
            style: TextStyle(color: context.colors.muted, fontSize: 13),
          ),
          const SizedBox(height: 8),
          Text(
            '所有记录仅保存在此设备，不收集个人信息。',
            style: TextStyle(color: context.colors.muted, fontSize: 12),
          ),
        ],
      ),
    ),
  );

  Widget _setting(
    IconData icon,
    String title,
    Widget trailing, {
    VoidCallback? onTap,
    String? subtitle,
  }) => InkWell(
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 72),
      decoration: BoxDecoration(
        border: Border(bottom: BorderSide(color: context.colors.line)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 21, color: context.colors.muted),
          const SizedBox(width: 14),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 14),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: const TextStyle(fontSize: 14)),
                  if (subtitle != null) ...[
                    const SizedBox(height: 5),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 12,
                        color: context.colors.muted,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          const SizedBox(width: 12),
          trailing,
        ],
      ),
    ),
  );

  Widget _segmented(
    List<String> labels,
    int selected,
    ValueChanged<int> onChange, {
    List<IconData>? icons,
  }) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: context.colors.field,
      borderRadius: BorderRadius.circular(8),
    ),
    child: Row(
      children: List.generate(
        labels.length,
        (i) => Expanded(
          child: Semantics(
            selected: i == selected,
            button: true,
            child: InkWell(
              key: Key('tab-${labels[i]}'),
              onTap: () => onChange(i),
              borderRadius: BorderRadius.circular(6),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                height: 44,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                decoration: BoxDecoration(
                  color: i == selected
                      ? context.colors.surface
                      : Colors.transparent,
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: i == selected
                      ? [
                          const BoxShadow(
                            color: Color(0x0B202B2B),
                            blurRadius: 4,
                            offset: Offset(0, 1),
                          ),
                        ]
                      : [],
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    if (icons != null) ...[
                      Icon(
                        icons[i],
                        size: 16,
                        color: i == selected
                            ? context.colors.primary
                            : context.colors.muted,
                      ),
                      const SizedBox(width: 7),
                    ],
                    Flexible(
                      child: Text(
                        labels[i],
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: i == selected
                              ? FontWeight.w600
                              : FontWeight.w400,
                          color: i == selected
                              ? context.colors.primary
                              : context.colors.muted,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
