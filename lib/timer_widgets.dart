import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'design.dart';
import 'models.dart';

class TimerDial extends StatefulWidget {
  const TimerDial({
    required this.seconds,
    this.label = '专注时间',
    this.progress = 0,
    this.footer,
    this.onEdit,
    this.paused = false,
    this.rest = false,
    this.completed = false,
    this.running = false,
    this.phaseEndsAt,
    this.phaseDurationMs = 0,
    this.action,
    super.key,
  });
  final int seconds;
  final String label;
  final double progress;
  final Widget? footer;
  final VoidCallback? onEdit;
  final bool paused;
  final bool rest;
  final bool completed;
  final bool running;
  final DateTime? phaseEndsAt;
  final int phaseDurationMs;
  final Widget? action;

  @override
  State<TimerDial> createState() => _TimerDialState();
}

class _TimerDialState extends State<TimerDial>
    with SingleTickerProviderStateMixin {
  late final AnimationController _light = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 2),
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _updateAnimation();
  }

  @override
  void didUpdateWidget(TimerDial oldWidget) {
    super.didUpdateWidget(oldWidget);
    _updateAnimation();
  }

  void _updateAnimation() {
    if (widget.running && !MediaQuery.disableAnimationsOf(context)) {
      if (!_light.isAnimating) _light.repeat();
    } else {
      _light.stop();
    }
  }

  @override
  void dispose() {
    _light.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.rest ? context.colors.amber : context.colors.primary;
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380),
        child: AspectRatio(
          aspectRatio: 1,
          child: LayoutBuilder(
            builder: (context, constraints) {
              final compact =
                  constraints.maxWidth < 250 &&
                  widget.onEdit == null &&
                  !widget.completed;
              final inset = compact
                  ? const EdgeInsets.symmetric(horizontal: 24, vertical: 32)
                  : const EdgeInsets.all(36);
              final details = Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (widget.completed)
                    Icon(
                      LucideIcons.circleCheck,
                      color: context.colors.primary,
                      size: 28,
                    )
                  else
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (widget.paused) ...[
                          Icon(
                            LucideIcons.pause,
                            size: 12,
                            color: context.colors.amber,
                          ),
                          const SizedBox(width: 5),
                        ],
                        Flexible(
                          child: Text(
                            widget.paused ? '已暂停' : widget.label,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 14,
                              color: widget.paused
                                  ? context.colors.amber
                                  : context.colors.muted,
                            ),
                          ),
                        ),
                      ],
                    ),
                  SizedBox(height: compact ? 6 : 14),
                  if (widget.completed)
                    const Text(
                      '完成这一刻',
                      style: TextStyle(
                        fontSize: 30,
                        fontWeight: FontWeight.w600,
                      ),
                    )
                  else
                    Semantics(
                      label: '剩余 ${durationLabel(widget.seconds)}',
                      button: widget.onEdit != null,
                      child: InkWell(
                        key: const Key('timer-value'),
                        onTap: widget.onEdit,
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.symmetric(vertical: 2),
                          child: FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              clockTime(widget.seconds),
                              style: TextStyle(
                                fontSize: constraints.maxWidth < 300 ? 52 : 64,
                                height: 1.1,
                                fontWeight: FontWeight.w500,
                                color: context.colors.ink,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  SizedBox(height: compact ? 6 : 16),
                  if (widget.onEdit != null)
                    IconButton(
                      tooltip: '设置时长',
                      onPressed: widget.onEdit,
                      icon: const Icon(LucideIcons.slidersHorizontal, size: 18),
                      style: IconButton.styleFrom(
                        backgroundColor: context.colors.field,
                        foregroundColor: context.colors.muted,
                        minimumSize: const Size(44, 44),
                      ),
                    )
                  else if (widget.footer != null)
                    widget.footer!
                  else
                    const SizedBox(height: 32),
                ],
              );
              return Stack(
                alignment: Alignment.center,
                children: [
                  Positioned.fill(
                    child: CustomPaint(
                      painter: _DialPainter(
                        palette: context.colors,
                        progress: widget.progress,
                        color: color,
                        compact: compact,
                        paused: widget.paused,
                        completed: widget.completed,
                        running: widget.running,
                        phaseEndsAt: widget.phaseEndsAt,
                        phaseDurationMs: widget.phaseDurationMs,
                        light: _light,
                      ),
                    ),
                  ),
                  Padding(
                    padding: inset,
                    child: compact
                        ? FittedBox(
                            fit: BoxFit.scaleDown,
                            child: SizedBox(
                              width: constraints.maxWidth - inset.horizontal,
                              child: details,
                            ),
                          )
                        : details,
                  ),
                  if (widget.action != null)
                    Positioned(
                      right: 8,
                      bottom: 8,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          color: context.colors.canvas,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: context.colors.canvas,
                            width: 5,
                          ),
                        ),
                        child: widget.action!,
                      ),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _DialPainter extends CustomPainter {
  _DialPainter({
    required this.palette,
    required this.progress,
    required this.color,
    required this.compact,
    required this.paused,
    required this.completed,
    required this.running,
    required this.phaseEndsAt,
    required this.phaseDurationMs,
    required this.light,
  }) : super(repaint: light);
  final double progress;
  final AppPalette palette;
  final Color color;
  final bool compact;
  final bool paused;
  final bool completed;
  final bool running;
  final DateTime? phaseEndsAt;
  final int phaseDurationMs;
  final Animation<double> light;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final tickScale = compact ? size.shortestSide / 250 : 1.0;
    final radius = size.shortestSide / 2 - 27 * tickScale;
    canvas.drawCircle(center, radius - 6, Paint()..color = palette.surface);
    for (var i = 0; i < 60; i++) {
      final angle = i * math.pi / 30 - math.pi / 2;
      final major = i % 5 == 0;
      final start = radius + 16 * tickScale;
      final end = start + (major ? 7 : 4) * tickScale;
      canvas.drawLine(
        center + Offset(math.cos(angle) * start, math.sin(angle) * start),
        center + Offset(math.cos(angle) * end, math.sin(angle) * end),
        Paint()
          ..color = major ? palette.muted.withValues(alpha: .45) : palette.line
          ..strokeWidth = major ? 1.5 : 1,
      );
    }
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 6
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, paint..color = palette.line);
    // Repaint on display frames, using the deadline rather than ticker steps.
    final remaining = running && phaseEndsAt != null && phaseDurationMs > 0
        ? (phaseEndsAt!.difference(DateTime.now()).inMicroseconds /
                  (phaseDurationMs * 1000))
              .clamp(0.0, 1.0)
        : 1 - progress;
    final sweep = completed ? math.pi * 2 : remaining * math.pi * 2;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final colors = paused || color == palette.amber
        ? [const Color(0xFFCCAC69), palette.amber, const Color(0xFFE3BF68)]
        : palette.dialGradient;
    canvas.drawArc(
      rect,
      -math.pi / 2,
      sweep,
      false,
      paint
        ..shader = SweepGradient(
          colors: colors,
          transform: const GradientRotation(-math.pi / 2),
        ).createShader(rect),
    );
    if (sweep <= 0 || completed) return;
    final angle = -math.pi / 2 + sweep;
    final end =
        center + Offset(math.cos(angle) * radius, math.sin(angle) * radius);
    final headColor = paused ? palette.amber : colors.last;
    if (running) {
      final pulse = .7 + .3 * math.sin(light.value * math.pi * 2);
      final trail = math.min(sweep, .4);
      canvas.drawArc(
        rect,
        angle - trail,
        trail,
        false,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 11
          ..strokeCap = StrokeCap.round
          ..color = headColor.withValues(alpha: .2 * pulse)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
      canvas.drawCircle(
        end,
        9,
        Paint()
          ..color = headColor.withValues(alpha: .5 * pulse)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 5),
      );
    }
    canvas.drawCircle(end, 6, Paint()..color = headColor);
    canvas.drawCircle(end, 2.5, Paint()..color = palette.surface);
  }

  @override
  bool shouldRepaint(_DialPainter oldDelegate) =>
      palette != oldDelegate.palette ||
      progress != oldDelegate.progress ||
      color != oldDelegate.color ||
      compact != oldDelegate.compact ||
      paused != oldDelegate.paused ||
      completed != oldDelegate.completed ||
      running != oldDelegate.running ||
      phaseEndsAt != oldDelegate.phaseEndsAt ||
      phaseDurationMs != oldDelegate.phaseDurationMs;
}

class PlanCard extends StatelessWidget {
  const PlanCard({
    required this.plan,
    required this.onStart,
    required this.onEdit,
    required this.onDuplicate,
    required this.onDelete,
    super.key,
  });
  final TimerPlan plan;
  final VoidCallback onStart;
  final VoidCallback onEdit;
  final VoidCallback onDuplicate;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final color = context
        .colors
        .planColors[plan.color % context.colors.planColors.length];
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: context.colors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: context.colors.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              IconTile(planIcons[plan.color % planIcons.length], color: color),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      plan.name,
                      style: Theme.of(context).textTheme.titleMedium,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '${plan.steps.length} 个阶段 · ${plan.rounds} 轮循环',
                      style: TextStyle(
                        color: context.colors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              PopupMenuButton<String>(
                tooltip: '分组操作',
                icon: Icon(
                  LucideIcons.ellipsis,
                  size: 20,
                  color: context.colors.muted,
                ),
                onSelected: (value) {
                  switch (value) {
                    case 'edit':
                      onEdit();
                    case 'duplicate':
                      onDuplicate();
                    case 'delete':
                      onDelete();
                  }
                },
                itemBuilder: (_) => [
                  _menu(context, 'edit', LucideIcons.pencil, '编辑分组'),
                  _menu(context, 'duplicate', LucideIcons.copy, '复制分组'),
                  _menu(context, 'delete', LucideIcons.trash2, '删除分组'),
                ],
              ),
            ],
          ),
          const SizedBox(height: 20),
          ...plan.steps
              .take(3)
              .map(
                (step) => Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    children: [
                      Container(
                        width: 5,
                        height: 5,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          step.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 13),
                        ),
                      ),
                      Text(
                        shortDuration(step.workSeconds),
                        style: TextStyle(
                          fontSize: 13,
                          color: context.colors.muted,
                        ),
                      ),
                      if (step.restSeconds > 0) ...[
                        const SizedBox(width: 10),
                        Text(
                          '休 ${shortDuration(step.restSeconds)}',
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
          if (plan.steps.length > 3)
            Text(
              '另有 ${plan.steps.length - 3} 个阶段',
              style: TextStyle(fontSize: 12, color: context.colors.muted),
            ),
          const SizedBox(height: 10),
          const Divider(),
          const SizedBox(height: 16),
          Row(
            children: [
              Icon(LucideIcons.clock3, size: 15, color: context.colors.muted),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  shortDuration(plan.totalSeconds),
                  style: const TextStyle(
                    fontWeight: FontWeight.w500,
                    fontSize: 13,
                  ),
                ),
              ),
              FilledButton.icon(
                key: Key('start-plan-${plan.id}'),
                onPressed: onStart,
                style: FilledButton.styleFrom(
                  minimumSize: const Size(92, 44),
                  backgroundColor: color.withValues(alpha: .09),
                  foregroundColor: color,
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                ),
                icon: const Icon(LucideIcons.play, size: 16),
                label: const Text('开始', style: TextStyle(fontSize: 13)),
              ),
            ],
          ),
        ],
      ),
    );
  }

  PopupMenuItem<String> _menu(
    BuildContext context,
    String value,
    IconData icon,
    String label,
  ) => PopupMenuItem(
    value: value,
    child: Row(
      children: [
        Icon(
          icon,
          size: 18,
          color: value == 'delete' ? context.colors.red : context.colors.ink,
        ),
        const SizedBox(width: 12),
        Text(
          label,
          style: TextStyle(
            color: value == 'delete' ? context.colors.red : context.colors.ink,
          ),
        ),
      ],
    ),
  );
}

class NextStagePreview extends StatelessWidget {
  const NextStagePreview({required this.session, super.key});
  final TimerSession session;

  @override
  Widget build(BuildContext context) {
    final nextIndex = session.index + 1;
    final next = nextIndex < session.phases.length
        ? session.phases[nextIndex]
        : null;
    final round = next != null && (session.plan?.rounds ?? 1) > 1
        ? ' · 第 ${next.round} 轮'
        : '';
    final accent = TextStyle(
      color: context.colors.primary,
      fontSize: 13,
      fontWeight: FontWeight.w600,
    );
    return Container(
      key: const Key('next-stage'),
      constraints: const BoxConstraints(minHeight: 52),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: context.colors.soft,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        children: [
          Text('下一步', style: accent),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              next == null ? '本组结束' : '${next.name}$round',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
            ),
          ),
          if (next != null) ...[
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 100),
              child: Text(
                durationLabel(next.seconds),
                textAlign: TextAlign.end,
                style: accent,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

class StageTimeline extends StatelessWidget {
  const StageTimeline({required this.session, super.key});
  final TimerSession session;

  @override
  Widget build(BuildContext context) {
    final phases = session.phases;
    final start = session.index;
    final visible = phases.skip(start).take(8).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        SectionHeading(
          '计时进程',
          trailing: Text(
            '${session.index + 1} / ${phases.length}',
            style: TextStyle(color: context.colors.muted, fontSize: 12),
          ),
        ),
        ...List.generate(visible.length, (i) {
          final phase = visible[i];
          final active = i == 0;
          return Container(
            padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 14),
            decoration: BoxDecoration(
              color: active ? context.colors.soft : Colors.transparent,
              borderRadius: BorderRadius.circular(6),
            ),
            child: Row(
              children: [
                Icon(
                  active ? LucideIcons.audioLines : LucideIcons.circle,
                  size: active ? 18 : 12,
                  color: active ? context.colors.primary : context.colors.muted,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    '${phase.name}${session.plan!.rounds > 1 ? ' · 第 ${phase.round} 轮' : ''}',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: active ? FontWeight.w600 : FontWeight.w400,
                      color: active
                          ? context.colors.primary
                          : context.colors.ink,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  clockTime(active ? session.remainingSeconds : phase.seconds),
                  style: TextStyle(
                    color: active
                        ? context.colors.primary
                        : context.colors.muted,
                    fontFeatures: const [FontFeature.tabularFigures()],
                  ),
                ),
              ],
            ),
          );
        }),
        if (phases.length - start > visible.length)
          Padding(
            padding: const EdgeInsets.all(14),
            child: Text(
              '后续还有 ${phases.length - start - visible.length} 个计时阶段',
              style: TextStyle(color: context.colors.muted, fontSize: 12),
            ),
          ),
      ],
    );
  }
}
