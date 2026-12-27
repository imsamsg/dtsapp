import 'package:flutter/widgets.dart';

/// The controls the guided tour points at.
enum TourTargetId { menu, workspace, serverStatus, alerts, scan }

/// One key per control. Only the overview page sets [TourTargetScope] on, so
/// each key is used once even while another page is pushed on top.
class TourTargets {
  TourTargets._();

  static final Map<TourTargetId, GlobalKey> keys = {
    for (final id in TourTargetId.values) id: GlobalKey(debugLabel: 'tour:${id.name}'),
  };
}

/// Turns tour targets on for the page below it.
class TourTargetScope extends InheritedWidget {
  const TourTargetScope({super.key, required this.enabled, required super.child});

  final bool enabled;

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TourTargetScope>()?.enabled ?? false;

  @override
  bool updateShouldNotify(TourTargetScope oldWidget) => oldWidget.enabled != enabled;
}

/// Marks [child] as the control for [id] when the page has tour targets on.
class TourTarget extends StatelessWidget {
  const TourTarget({super.key, required this.id, required this.child});

  final TourTargetId id;
  final Widget child;

  @override
  Widget build(BuildContext context) =>
      TourTargetScope.of(context) ? KeyedSubtree(key: TourTargets.keys[id], child: child) : child;
}
