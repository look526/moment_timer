import 'package:flutter/material.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';

import 'controller.dart';
import 'design.dart';

class PlanOrderPage extends StatelessWidget {
  const PlanOrderPage({required this.controller, super.key});

  final AppController controller;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      final plans = controller.plans;
      final touch = switch (Theme.of(context).platform) {
        TargetPlatform.android ||
        TargetPlatform.iOS ||
        TargetPlatform.fuchsia => true,
        _ => false,
      };
      return Scaffold(
        appBar: AppBar(
          leading: IconButton(
            onPressed: () => Navigator.pop(context),
            tooltip: '返回',
            icon: const Icon(LucideIcons.arrowLeft),
          ),
          title: const Text('分组排序'),
          backgroundColor: context.colors.canvas,
          surfaceTintColor: Colors.transparent,
          actions: [
            TextButton(
              onPressed: controller.hasCustomPlanOrder
                  ? controller.resetPlanOrder
                  : null,
              child: const Text('按创建时间'),
            ),
            const SizedBox(width: 8),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 700),
              child: ReorderableListView.builder(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                buildDefaultDragHandles: false,
                itemCount: plans.length,
                onReorderItem: controller.movePlan,
                itemBuilder: (context, index) {
                  final plan = plans[index];
                  final color = plan.color % planIcons.length;
                  final handle = SizedBox.square(
                    dimension: 40,
                    child: Icon(
                      LucideIcons.gripVertical,
                      size: 20,
                      color: context.colors.muted,
                    ),
                  );
                  final row = ListTile(
                    contentPadding: const EdgeInsets.symmetric(horizontal: 8),
                    horizontalTitleGap: 8,
                    minTileHeight: 64,
                    leading: IconTile(
                      planIcons[color],
                      color: context.colors.planColors[color],
                      size: 40,
                    ),
                    title: Text(plan.name),
                    trailing: touch
                        ? handle
                        : ReorderableDragStartListener(
                            index: index,
                            child: Tooltip(
                              message: '拖动排序',
                              child: ColoredBox(
                                color: Colors.transparent,
                                child: handle,
                              ),
                            ),
                          ),
                  );
                  final key = Key('move-plan-${plan.id}');
                  return touch
                      ? ReorderableDelayedDragStartListener(
                          key: key,
                          index: index,
                          child: ColoredBox(
                            color: Colors.transparent,
                            child: row,
                          ),
                        )
                      : KeyedSubtree(key: key, child: row);
                },
              ),
            ),
          ),
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          minimum: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: Text(
            '长按拖动排序',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      );
    },
  );
}
