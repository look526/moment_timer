import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'design.dart';
import 'duration_picker.dart';
import 'models.dart';

class _DraftStep {
  _DraftStep(TimerStep step)
    : name = TextEditingController(text: step.name),
      work = step.workSeconds,
      rest = step.restSeconds;
  final key = UniqueKey();
  final TextEditingController name;
  int work;
  int rest;
  TimerStep get value =>
      TimerStep(name: name.text.trim(), workSeconds: work, restSeconds: rest);
}

class PlanEditor extends StatefulWidget {
  const PlanEditor({this.plan, super.key});
  final TimerPlan? plan;

  @override
  State<PlanEditor> createState() => _PlanEditorState();
}

class _PlanEditorState extends State<PlanEditor> {
  final _form = GlobalKey<FormState>();
  late final _name = TextEditingController(text: widget.plan?.name ?? '');
  late final List<_DraftStep> _steps =
      (widget.plan?.steps ??
              [const TimerStep(name: '专注', workSeconds: 60, restSeconds: 30)])
          .map(_DraftStep.new)
          .toList();
  final List<_DraftStep> _removedSteps = [];
  late int _rounds = widget.plan?.rounds ?? 1;
  late int _color = widget.plan?.color ?? 0;
  bool _dirty = false;

  TimerPlan get _plan => TimerPlan(
    id: widget.plan?.id ?? DateTime.now().microsecondsSinceEpoch.toString(),
    name: _name.text.trim(),
    steps: _steps.map((s) => s.value).toList(),
    rounds: _rounds,
    color: _color,
  );

  @override
  void dispose() {
    _name.dispose();
    for (final step in [..._steps, ..._removedSteps]) {
      step.name.dispose();
    }
    super.dispose();
  }

  Future<void> _close() async {
    if (!_dirty ||
        await confirmAction(
          context,
          title: '放弃本次修改？',
          message: '未保存的分组内容将不会保留。',
          confirm: '放弃修改',
        )) {
      if (mounted) Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    canPop: !_dirty,
    onPopInvokedWithResult: (didPop, result) {
      if (!didPop) _close();
    },
    child: Scaffold(
      appBar: AppBar(
        leading: IconButton(
          onPressed: _close,
          tooltip: '返回',
          icon: const Icon(LucideIcons.arrowLeft),
        ),
        title: Text(widget.plan == null ? '新建分组' : '编辑分组'),
        centerTitle: true,
        backgroundColor: context.colors.canvas,
        surfaceTintColor: Colors.transparent,
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: Form(
            key: _form,
            autovalidateMode: AutovalidateMode.onUserInteraction,
            onChanged: () => _dirty = true,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(24, 24, 24, 32),
              children: [
                const SectionHeading('分组信息'),
                TextFormField(
                  key: const Key('plan-name'),
                  controller: _name,
                  maxLength: 24,
                  decoration: const InputDecoration(
                    labelText: '分组名称',
                    hintText: '例如：晨间训练',
                    counterText: '',
                  ),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? '请输入分组名称' : null,
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Expanded(child: Text('分组标记')),
                    ...List.generate(
                      context.colors.planColors.length,
                      (i) => Padding(
                        padding: const EdgeInsets.only(left: 10),
                        child: IconButton(
                          tooltip: ['专注', '运动', '放松'][i],
                          isSelected: _color == i,
                          onPressed: () => setState(() {
                            _color = i;
                            _dirty = true;
                          }),
                          style: IconButton.styleFrom(
                            backgroundColor: context.colors.planColors[i]
                                .withValues(alpha: .09),
                            side: _color == i
                                ? BorderSide(
                                    color: context.colors.planColors[i],
                                  )
                                : BorderSide.none,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8),
                            ),
                          ),
                          icon: Icon(
                            planIcons[i],
                            color: context.colors.planColors[i],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 22),
                const Divider(),
                const SizedBox(height: 20),
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        '循环次数',
                        style: TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ),
                    IconButton.outlined(
                      tooltip: '减少循环',
                      onPressed: _rounds > 1
                          ? () => setState(() {
                              _rounds--;
                              _dirty = true;
                            })
                          : null,
                      icon: const Icon(LucideIcons.minus, size: 18),
                    ),
                    SizedBox(
                      width: 54,
                      child: Text(
                        '$_rounds',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    IconButton.outlined(
                      tooltip: '增加循环',
                      onPressed: _rounds < 12
                          ? () => setState(() {
                              _rounds++;
                              _dirty = true;
                            })
                          : null,
                      icon: const Icon(LucideIcons.plus, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 28),
                SectionHeading(
                  '计时阶段',
                  trailing: Text(
                    '${_steps.length} 个阶段',
                    style: TextStyle(color: context.colors.muted, fontSize: 12),
                  ),
                ),
                ReorderableListView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  buildDefaultDragHandles: false,
                  itemCount: _steps.length,
                  onReorderItem: (oldIndex, newIndex) => setState(() {
                    _steps.insert(newIndex, _steps.removeAt(oldIndex));
                    _dirty = true;
                  }),
                  itemBuilder: (context, index) => _stepTile(index),
                ),
                const SizedBox(height: 4),
                OutlinedButton.icon(
                  key: const Key('add-stage'),
                  onPressed: _steps.length >= 20
                      ? null
                      : () => setState(() {
                          _steps.add(
                            _DraftStep(
                              TimerStep(
                                name: '阶段 ${_steps.length + 1}',
                                workSeconds: 60,
                              ),
                            ),
                          );
                          _dirty = true;
                        }),
                  icon: const Icon(LucideIcons.plus, size: 18),
                  label: Text(_steps.length >= 20 ? '最多 20 个阶段' : '添加阶段'),
                ),
              ],
            ),
          ),
        ),
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          decoration: BoxDecoration(
            color: context.colors.surface,
            border: Border(top: BorderSide(color: context.colors.line)),
          ),
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 16),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 652),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '总时长',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.colors.muted,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          durationLabel(_plan.totalSeconds),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 16),
                  FilledButton.icon(
                    key: const Key('save-plan'),
                    onPressed: () {
                      if (!_form.currentState!.validate()) return;
                      _dirty = false;
                      Navigator.pop(context, _plan);
                    },
                    icon: const Icon(LucideIcons.check, size: 18),
                    label: const Text('保存分组'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );

  Widget _stepTile(int index) {
    final step = _steps[index];
    return Container(
      key: step.key,
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: context.colors.surface,
        border: Border.all(color: context.colors.line),
        borderRadius: BorderRadius.circular(8),
      ),
      child: Column(
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Text(
                (index + 1).toString().padLeft(2, '0'),
                style: TextStyle(
                  color: context.colors.primary,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: TextFormField(
                  controller: step.name,
                  maxLength: 20,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                  decoration: const InputDecoration(
                    hintText: '阶段名称',
                    counterText: '',
                    filled: false,
                    border: InputBorder.none,
                    enabledBorder: InputBorder.none,
                    focusedBorder: InputBorder.none,
                    contentPadding: EdgeInsets.symmetric(vertical: 8),
                  ),
                  validator: (v) =>
                      v == null || v.trim().isEmpty ? '请输入阶段名称' : null,
                ),
              ),
              ReorderableDragStartListener(
                index: index,
                child: Padding(
                  padding: EdgeInsets.all(10),
                  child: Tooltip(
                    message: '拖动排序',
                    child: Icon(
                      LucideIcons.gripVertical,
                      size: 18,
                      color: context.colors.muted,
                    ),
                  ),
                ),
              ),
              IconButton(
                tooltip: '删除阶段',
                onPressed: _steps.length > 1
                    ? () => setState(() {
                        _removedSteps.add(_steps.removeAt(index));
                        _dirty = true;
                      })
                    : null,
                icon: const Icon(LucideIcons.x, size: 18),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: _durationField(
                  '计时',
                  step.work,
                  false,
                  (v) => step.work = v,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _durationField(
                  '休息',
                  step.rest,
                  true,
                  (v) => step.rest = v,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _durationField(
    String label,
    int value,
    bool rest,
    ValueChanged<int> onChanged,
  ) => InkWell(
    borderRadius: BorderRadius.circular(6),
    onTap: () async {
      final result = await pickDuration(
        context,
        seconds: value,
        title: '$label时长',
        allowZero: rest,
      );
      if (result != null) {
        setState(() {
          onChanged(result);
          _dirty = true;
        });
      }
    },
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      decoration: BoxDecoration(
        color: context.colors.canvas,
        borderRadius: BorderRadius.circular(6),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label,
            style: TextStyle(color: context.colors.muted, fontSize: 12),
          ),
          const SizedBox(height: 5),
          Row(
            children: [
              Expanded(
                child: Text(
                  value == 0 ? '不休息' : clockTime(value),
                  style: const TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
              Icon(
                LucideIcons.chevronDown,
                size: 14,
                color: context.colors.muted,
              ),
            ],
          ),
        ],
      ),
    ),
  );
}
