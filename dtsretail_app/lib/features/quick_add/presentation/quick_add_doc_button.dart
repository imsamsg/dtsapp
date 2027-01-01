import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../app/theme/app_theme.dart';
import '../../../core/voice/voice_settings.dart';
import '../../authentication/presentation/providers/auth_providers.dart';
import '../domain/quick_add.dart';
import 'quick_add_providers.dart';
import 'quick_add_widgets.dart';

/// Room to leave under a list so the floating button does not cover its last
/// row. Zero while the button is not shown.
double quickAddClearance(WidgetRef ref) {
  final auth = ref.watch(authStateProvider);
  if (auth is! AuthAuthenticated) return 0;
  final branch = (companyId: auth.session.companyId, branchId: auth.session.branchId);
  return ref.watch(quickAddProvider(branch).select((state) => state.floating != null)) ? 68 : 0;
}

/// Floating shortcut to the document Quick Add is adding to.
class QuickAddDocButton extends ConsumerWidget {
  const QuickAddDocButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final auth = ref.watch(authStateProvider);
    if (auth is! AuthAuthenticated) return const SizedBox.shrink();
    final branch = (companyId: auth.session.companyId, branchId: auth.session.branchId);
    final state = ref.watch(quickAddProvider(branch));
    final doc = state.floating;
    if (doc == null) return const SizedBox.shrink();
    final t = context.tokens;
    final pinned = state.pin?.isSame(doc.type, doc.docNo) ?? false;
    // The voice button sits in the same corner.
    final voice = ref.watch(voiceSettingsProvider).enabled;

    void open(QuickAddDoc doc) {
      final path = doc.type == QuickAddType.pick ? '/stock-picks' : '/stock-counts';
      context.push('$path/${branch.companyId}/${branch.branchId}/${doc.docNo}');
    }

    Future<void> menu() async {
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
      if (!context.mounted) return;
      if (choice is QuickAddDoc) open(choice);
      if (choice == 'hide') ref.read(quickAddProvider(branch).notifier).hide();
    }

    return Padding(
      padding: EdgeInsets.only(bottom: voice ? 70 : 0),
      child: Material(
        color: t.text,
        elevation: 6,
        borderRadius: BorderRadius.circular(16),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          key: const Key('quick_add_fab'),
          onTap: () => open(doc),
          onLongPress: menu,
          child: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(quickAddIcon(doc.type), size: 22, color: const Color(0xFFF59E0B)),
                const SizedBox(width: 8),
                Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(doc.docNo, style: TextStyle(color: t.bg, fontSize: 13, fontWeight: FontWeight.w700)),
                    Text(
                      '${doc.type.label} · ${doc.warehouse}',
                      style: TextStyle(color: t.bg.withValues(alpha: .75), fontSize: 11),
                    ),
                  ],
                ),
                const SizedBox(width: 8),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                  decoration: BoxDecoration(color: const Color(0xFFF59E0B), borderRadius: BorderRadius.circular(9)),
                  child: Text(
                    '${doc.itemCount}',
                    style: const TextStyle(color: Color(0xFF1C1300), fontSize: 12, fontWeight: FontWeight.w800),
                  ),
                ),
                if (pinned) ...[
                  const SizedBox(width: 6),
                  Icon(Icons.push_pin, size: 16, color: t.bg, semanticLabel: 'Kept for next adds'),
                ],
                IconButton(
                  tooltip: 'Recent documents',
                  constraints: const BoxConstraints.tightFor(width: 36, height: 48),
                  padding: EdgeInsets.zero,
                  icon: Icon(Icons.expand_less_rounded, color: t.bg),
                  onPressed: menu,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
