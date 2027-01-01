import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../shared/widgets/app_toast.dart';
import '../../authentication/presentation/providers/auth_providers.dart';
import '../../product/domain/entities/product.dart';
import '../domain/quick_add.dart';
import 'pinned_confirm_dialog.dart';
import 'quick_add_providers.dart';
import 'quick_add_sheet.dart';
import 'quick_add_widgets.dart';

/// Puts [product] into an adjustment, count or pick: a short confirmation while
/// a document is kept, the full sheet otherwise.
Future<void> startQuickAdd(BuildContext context, Product product) async {
  // The row or card that asked may scroll away; the navigator stays.
  final host = Navigator.of(context, rootNavigator: true).context;
  final container = ProviderScope.containerOf(host, listen: false);
  final auth = container.read(authStateProvider);
  if (auth is! AuthAuthenticated) return;
  final session = auth.session;
  final branch = (companyId: session.companyId, branchId: session.branchId);
  final notifier = container.read(quickAddProvider(branch).notifier);
  await notifier.ready;
  if (!host.mounted) return;
  notifier.started();

  void added(QuickAddDoc doc, double qty) =>
      showAppToast(host, title: 'Added ${quickQty(qty)} to ${doc.docNo}', message: product.productTitle);

  String? notice;
  final pin = container.read(quickAddProvider(branch)).pin;
  if (pin != null && (pin.type != QuickAddType.count || pin.shelf != null)) {
    final outcome = await showDialog<PinnedOutcome>(
      context: host,
      barrierDismissible: false,
      builder: (_) => PinnedConfirmDialog(session: session, pin: pin, product: product),
    );
    switch (outcome) {
      case null:
        return;
      case PinnedAdded(:final doc, :final qty):
        await notifier.added(doc, pin: true);
        if (host.mounted) added(doc, qty);
        return;
      case PinnedGone():
        await notifier.forget(pin);
        notice = '${pin.docNo} is no longer open. Choose a document.';
      case PinnedChange():
        break;
    }
    if (!host.mounted) return;
  }

  final done = await showModalBottomSheet<QuickAddDone>(
    context: host,
    useRootNavigator: true,
    isScrollControlled: true,
    useSafeArea: true,
    constraints: const BoxConstraints(maxWidth: 560),
    builder: (_) => QuickAddSheet(session: session, product: product, notice: notice),
  );
  if (done != null && host.mounted) {
    showAppToast(host, title: done.title, message: done.message);
  }
}
