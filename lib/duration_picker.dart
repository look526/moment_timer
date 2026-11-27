import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'design.dart';
import 'models.dart';

Future<int?> pickDuration(
  BuildContext context, {
  required int seconds,
  String title = '设置时长',
  bool allowZero = false,
}) => showModalBottomSheet<int>(
  context: context,
  isScrollControlled: true,
  constraints: const BoxConstraints(maxWidth: 520),
  shape: const RoundedRectangleBorder(
    borderRadius: BorderRadius.vertical(top: Radius.circular(8)),
  ),
  builder: (_) =>
      DurationPickerSheet(seconds: seconds, title: title, allowZero: allowZero),
);

class DurationPickerSheet extends StatefulWidget {
  const DurationPickerSheet({
    required this.seconds,
    required this.title,
    required this.allowZero,
    super.key,
  });
  final int seconds;
  final String title;
  final bool allowZero;

  @override
  State<DurationPickerSheet> createState() => _DurationPickerSheetState();
}

class _DurationPickerSheetState extends State<DurationPickerSheet> {
  late int hours = widget.seconds ~/ 3600;
  late int minutes = widget.seconds % 3600 ~/ 60;
  late int seconds = widget.seconds % 60;
  late final _hourController = FixedExtentScrollController(initialItem: hours);
  late final _minuteController = FixedExtentScrollController(
    initialItem: minutes,
  );
  late final _secondController = FixedExtentScrollController(
    initialItem: seconds,
  );
  int get value => hours * 3600 + minutes * 60 + seconds;

  @override
  void dispose() {
    _hourController.dispose();
    _minuteController.dispose();
    _secondController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.fromLTRB(24, 12, 24, 24),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 32,
            height: 4,
            decoration: BoxDecoration(
              color: context.colors.line,
              borderRadius: BorderRadius.circular(2),
            ),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: Text(
                  widget.title,
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              IconButton(
                tooltip: '关闭',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(LucideIcons.x),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _wheel(
                '小时',
                24,
                _hourController,
                (v) => setState(() => hours = v),
              ),
              _wheel(
                '分钟',
                60,
                _minuteController,
                (v) => setState(() => minutes = v),
              ),
              _wheel(
                '秒',
                60,
                _secondController,
                (v) => setState(() => seconds = v),
              ),
            ],
          ),
          const SizedBox(height: 20),
          SizedBox(
            width: double.infinity,
            child: FilledButton(
              key: const Key('confirm-duration'),
              onPressed: value == 0 && !widget.allowZero
                  ? null
                  : () => Navigator.pop(context, value),
              child: Text(
                value == 0 && !widget.allowZero
                    ? '时长需大于 0 秒'
                    : '确认 · ${value == 0 ? '不休息' : durationLabel(value)}',
              ),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _wheel(
    String label,
    int count,
    FixedExtentScrollController controller,
    ValueChanged<int> onChange,
  ) => Expanded(
    child: Column(
      children: [
        Text(
          label,
          style: TextStyle(color: context.colors.muted, fontSize: 13),
        ),
        const SizedBox(height: 12),
        SizedBox(
          height: 180,
          child: CupertinoPicker(
            scrollController: controller,
            itemExtent: 48,
            onSelectedItemChanged: onChange,
            selectionOverlay: CupertinoPickerDefaultSelectionOverlay(
              background: context.colors.primary.withValues(alpha: .10),
            ),
            children: List.generate(
              count,
              (i) => Center(
                child: Text(
                  i.toString().padLeft(2, '0'),
                  style: TextStyle(
                    fontSize: 28,
                    color: context.colors.ink,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    ),
  );
}
