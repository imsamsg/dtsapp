import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../authentication/presentation/providers/auth_providers.dart';
import '../domain/quick_add.dart';
import 'quick_add_providers.dart';
import 'quick_add_widgets.dart';

/// Where the tab sits, as a share of the page height. Dragging it moves it.
final quickAddTabY = ValueNotifier<double>(.58);

/// Puts the floating document tab on the right edge, at [quickAddTabY].
class QuickAddTabLocation extends FloatingActionButtonLocation {
  const QuickAddTabLocation();

  @override
  Offset getOffset(ScaffoldPrelayoutGeometry geometry) {
    final size = geometry.floatingActionButtonSize;
    final top = geometry.minInsets.top + 72;
    final bottom = math.max(top, geometry.contentBottom - size.height - 12);
    final y = (geometry.scaffoldSize.height * quickAddTabY.value - size.height / 2).clamp(top, bottom);
    return Offset(geometry.scaffoldSize.width - size.width - geometry.minInsets.right, y);
  }
}

/// Use with [QuickAddDocButton].
const quickAddTabLocation = QuickAddTabLocation();

/// Floating shortcut to the document Quick Add is adding to: a small tab on the
/// right edge that opens out to the full details when touched.
class QuickAddDocButton extends ConsumerStatefulWidget {
  const QuickAddDocButton({super.key});

  @override
  ConsumerState<QuickAddDocButton> createState() => _QuickAddDocButtonState();
}

class _QuickAddDocButtonState extends ConsumerState<QuickAddDocButton> {
  static const _amber = Color(0xFFF59E0B);
  bool _open = false;
  Timer? _closer;

  @override
  void dispose() {
    _closer?.cancel();
    super.dispose();
  }

  void _setOpen(bool open) {
    _closer?.cancel();
    if (open) _closer = Timer(const Duration(seconds: 6), () => _setOpen(false));
    if (mounted && open != _open) setState(() => _open = open);
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(authStateProvider);
    if (auth is! AuthAuthenticated) return const SizedBox.shrink();
    final branch = (companyId: auth.session.companyId, branchId: auth.session.branchId);
    final state = ref.watch(quickAddProvider(branch));
    final doc = state.floating;
    if (doc == null) return const SizedBox.shrink();
    final t = context.tokens;
    final pinned = state.pin?.isSame(doc.type, doc.docNo) ?? false;

    void open(QuickAddDoc doc) {
      _setOpen(false);
      final path = doc.type == QuickAddType.pick ? '/stock-picks' : '/stock-counts';
      context.push('$path/${branch.companyId}/${branch.branchId}/${doc.docNo}');
    }

    Future<void> menu() async {
      _closer?.cancel();
      final box = context.findRenderObject()! as RenderBox;
      final overlay = Overlay.of(context).context.findRenderObject()! as RenderBox;
      final at = box.localToGlobal(Offset.zero, ancestor: overlay);
      final choice = await showMenu<Object>(
        context: context,
        position: RelativeRect.fromLTRB(at.dx, at.dy - 56.0 * (state.recent.length + 1), 12, 0),
        items: [
          for (final recent in state.recent)
            PopupMenuItem(
              value: recent,
              child: Row(
                children: [
                  Icon(quickAddIcon(recent.type), size: 20),
                  const SizedBox(width: 10),
                  Text('${recent.docNo} · ${recent.warehouse}'),
                ],
              ),
            ),
          const PopupMenuItem(value: 'hide', child: Text('Hide until next Quick Add')),
        ],
      );
      if (!mounted) return;
      if (choice is QuickAddDoc) open(choice);
      if (choice == 'hide') {
        _setOpen(false);
        ref.read(quickAddProvider(branch).notifier).hide();
      } else if (_open) {
        _setOpen(true);
      }
    }

    final badge = Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(color: _amber, borderRadius: BorderRadius.circular(9)),
      child: Text(
        '${doc.itemCount}',
        style: const TextStyle(color: Color(0xFF1C1300), fontSize: 11, fontWeight: FontWeight.w800),
      ),
    );

    final tab = Semantics(
      button: true,
      label: '${doc.type.label} ${doc.docNo}, ${doc.itemCount} items. Show details',
      child: SizedBox(
        key: const Key('quick_add_fab_tab'),
        width: 44,
        height: 48,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Center(child: Icon(quickAddIcon(doc.type), size: 22, color: _amber)),
            Positioned(right: 2, top: 3, child: badge),
          ],
        ),
      ),
    );

    final details = Row(
      key: const Key('quick_add_fab'),
      mainAxisSize: MainAxisSize.min,
      children: [
        InkWell(
          onTap: () => open(doc),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 6, 6, 6),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(quickAddIcon(doc.type), size: 22, color: _amber),
                const SizedBox(width: 8),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      doc.docNo,
                      style: TextStyle(color: t.bg, fontSize: 13, fontWeight: FontWeight.w700),
                    ),
                    Text(
                      '${doc.type.label} · ${doc.warehouse}',
                      style: TextStyle(color: t.bg.withValues(alpha: .75), fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(width: 8),
                badge,
                if (pinned) ...[
                  const SizedBox(width: 6),
                  Icon(Icons.push_pin, size: 16, color: t.bg, semanticLabel: 'Kept for next adds'),
                ],
                const SizedBox(width: 4),
                Icon(Icons.open_in_new_rounded, size: 18, color: t.bg, semanticLabel: 'Open'),
              ],
            ),
          ),
        ),
        IconButton(
          tooltip: 'Recent documents',
          constraints: const BoxConstraints.tightFor(width: 36, height: 48),
          padding: EdgeInsets.zero,
          icon: Icon(Icons.expand_less_rounded, color: t.bg),
          onPressed: menu,
        ),
        IconButton(
          tooltip: 'Make small',
          constraints: const BoxConstraints.tightFor(width: 36, height: 48),
          padding: EdgeInsets.zero,
          icon: Icon(Icons.chevron_right_rounded, color: t.bg),
          onPressed: () => _setOpen(false),
        ),
      ],
    );

    return TapRegion(
      onTapOutside: (_) => _setOpen(false),
      child: GestureDetector(
        // Drag up or down to move it off what it covers.
        onVerticalDragUpdate: (d) {
          final height = MediaQuery.sizeOf(context).height;
          quickAddTabY.value = (quickAddTabY.value + d.delta.dy / height).clamp(.15, .9);
          setState(() {});
        },
        child: Material(
          color: t.text.withValues(alpha: _open ? 1 : .88),
          elevation: 6,
          shape: const RoundedRectangleBorder(borderRadius: BorderRadius.horizontal(left: Radius.circular(24))),
          clipBehavior: Clip.antiAlias,
          child: AnimatedSize(
            duration: const Duration(milliseconds: 220),
            curve: Curves.easeOutCubic,
            alignment: Alignment.centerRight,
            child: _open ? details : InkWell(onTap: () => _setOpen(true), onLongPress: menu, child: tab),
          ),
        ),
      ),
    );
  }
}
