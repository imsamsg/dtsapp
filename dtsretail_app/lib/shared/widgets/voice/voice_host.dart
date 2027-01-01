import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/voice/voice_command.dart';
import '../../../core/voice/voice_context.dart';
import '../../../core/voice/voice_settings.dart';
import '../../../core/voice/voice_speech.dart';
import '../../../features/authentication/presentation/providers/auth_providers.dart';
import '../../../features/product/presentation/providers/product_insights_providers.dart';
import '../warehouse_picker_sheet.dart';
import 'voice_capture_sheet.dart';

/// Mounted once per authenticated shell. Modal UI and navigation use the
/// existing app; no separate transaction state or executable deep links.
class VoiceHost extends ConsumerStatefulWidget {
  const VoiceHost({super.key, required this.currentPath, required this.child});
  final String currentPath;
  final Widget child;
  @override
  ConsumerState<VoiceHost> createState() => _VoiceHostState();
}

class _VoiceHostState extends ConsumerState<VoiceHost> with WidgetsBindingObserver, SingleTickerProviderStateMixin {
  late final AnimationController _hold;
  bool _busy = false;
  bool _foreground = true;
  int _epoch = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _foreground = WidgetsBinding.instance.lifecycleState == null ||
        WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;
    _hold = AnimationController(vsync: this, duration: const Duration(seconds: 2))
      ..addStatusListener((status) {
        if (status == AnimationStatus.completed && !_busy) {
          _hold.reset();
          unawaited(HapticFeedback.mediumImpact());
          unawaited(_runSession());
        }
      });
  }

  void _cancel() {
    _epoch++;
    _hold.reset();
    unawaited(ref.read(voiceSpeechProvider).cancel().catchError((Object _) {}));
  }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed ||
        (state == AppLifecycleState.inactive && ref.read(voiceSpeechProvider).preparing);
    if (!_foreground) _cancel();
  }
  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _epoch++;
    _hold.dispose();
    super.dispose();
  }

  String? _identity() {
    final auth = ref.read(authStateProvider);
    if (auth is! AuthAuthenticated) return null;
    return '${auth.session.loginId}\u0000${auth.session.companyId}\u0000${auth.session.branchId}';
  }

  Future<void> _runSession() async {
    final account = _identity();
    if (_busy || !_foreground || account == null || !ref.read(voiceSettingsProvider).enabled) return;
    FocusManager.instance.primaryFocus?.unfocus();
    final epoch = ++_epoch;
    setState(() => _busy = true);
    final speech = ref.read(voiceSpeechProvider);
    bool valid() => mounted && _foreground && epoch == _epoch &&
        ref.read(voiceSettingsProvider).enabled && _identity() == account;
    var failures = 0;
    try {
      while (valid()) {
        final pathAtCapture = widget.currentPath;
        speech.configureContext(pathAtCapture);
        final transcript = await showModalBottomSheet<String>(
          context: context, isScrollControlled: true, useRootNavigator: true,
          builder: (_) => VoiceCaptureSheet(
            speech: speech, accent: ref.read(voiceSettingsProvider).accent,
            onAccentChanged: (accent) => ref.read(voiceSettingsProvider.notifier)
                .update(ref.read(voiceSettingsProvider).copyWith(accent: accent)),
          ),
        );
        // The sheet starts cancellation on exit. Do not block routing on a
        // second platform call. A retry still waits for native cleanup.
        if (transcript == null || transcript.trim().isEmpty) {
          await speech.cancel().catchError((Object _) {});
        }
        if (!valid() || transcript == null || widget.currentPath != pathAtCapture) break;
        final command = parseVoiceCommand(transcript);
        if (command.intent == VoiceIntent.cancel) break;
        // Earlier replies must not hold back the Undo toast of a removal.
        ScaffoldMessenger.maybeOf(context)?.clearSnackBars();
        final result = transcript.trim().isEmpty || command.intent == VoiceIntent.unclear
            ? 'Not clear. Please speak again.'
            : await _dispatch(command, () => valid() && widget.currentPath == pathAtCapture);
        if (!valid()) break;
        final unclear = result.startsWith('Not clear') || result.contains('Please speak again');
        failures = unclear ? failures + 1 : 0;
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(SnackBar(content: Text(result)));
        if (ref.read(voiceSettingsProvider).spoken) {
          try { await speech.speak(result); } catch (_) { /* visual feedback remains */ }
        }
        // Listen again only when the command was not understood.
        if (!unclear || failures >= 3) break;
      }
    } catch (_) {
      if (valid()) {
        const message = 'Could not complete the voice command. Please try again.';
        ScaffoldMessenger.maybeOf(context)?.showSnackBar(const SnackBar(content: Text(message)));
        if (ref.read(voiceSettingsProvider).spoken) {
          try { await speech.speak(message); } catch (_) {}
        }
      }
    } finally {
      await speech.cancel().catchError((Object _) {});
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<String> _dispatch(VoiceCommand command, VoiceGuard valid) async {
    if (!valid()) return 'Command cancelled.';
    final auth = ref.read(authStateProvider);
    if (auth is! AuthAuthenticated) return 'Please sign in.';
    final session = auth.session;
    final router = GoRouter.of(context);
    switch (command.intent) {
      case VoiceIntent.navigate:
        // Push rather than replacing a potentially unsaved form.
        if (widget.currentPath != command.target) unawaited(router.push<void>(command.target));
        return 'Opening ${command.target.substring(1).replaceAll('-', ' ')}.';
      case VoiceIntent.back:
        if (!router.canPop()) return 'No previous screen.';
        if (await confirmVoiceAction(context, 'Go back?', 'Unsaved changes may be lost.') && valid()) {
          router.pop();
          return 'Going back.';
        }
        return 'Cancelled.';
      case VoiceIntent.search:
        unawaited(router.push<void>(Uri(path: '/products', queryParameters: {'barcode': command.target}).toString()));
        return 'Searching for ${command.target}.';
      case VoiceIntent.find:
        // Each search matches the text anywhere: at the start, middle or end.
        if (command.target == '/products') {
          unawaited(router.push<void>(Uri(path: '/products', queryParameters: {'barcode': command.query}).toString()));
          return 'Finding products with ${command.query}.';
        }
        final picks = command.target == '/stock-picks';
        unawaited(router.push<void>(Uri(path: '/search', queryParameters: {
          'q': command.query, 'scope': picks ? 'picks' : 'counts',
        }).toString()));
        return 'Finding stock ${picks ? 'picks' : 'counts'} with ${command.query}.';
      case VoiceIntent.create:
        final target = command.target.isEmpty ? widget.currentPath : command.target;
        if (target != '/stock-picks' && target != '/stock-counts') return 'Say create new stock pick or stock count.';
        String? selected;
        await showModalBottomSheet<void>(context: context, isScrollControlled: true, useRootNavigator: true,
            builder: (_) => WarehousePickerSheet(
              companyId: session.companyId, branchId: session.branchId,
              confirmLabel: target == '/stock-picks' ? 'Start pick' : 'Start count',
              onWarehouseSelected: (code) => selected = code,
            ));
        // The chooser returns its selection just after pop.
        await Future<void>.delayed(Duration.zero);
        if (selected == null || !valid()) return 'Creation cancelled.';
        unawaited(router.push<void>(Uri(path: '$target/new', queryParameters: {'whseCode': selected!}).toString()));
        return 'Opening new document.';
      case VoiceIntent.stock:
      case VoiceIntent.price:
        final products = await voiceProducts(ref, session.companyId, command.target);
        if (!valid() || !mounted) return 'Command cancelled.';
        if (products.isEmpty) return 'Product not found. Please speak again.';
        final product = await chooseVoiceProduct(context, products, command.target);
        if (product == null || !valid()) return 'Enquiry cancelled.';
        if (command.intent == VoiceIntent.price) {
          return '${product.productTitle}: retail price including GST ${product.priceWithGst.toStringAsFixed(2)}.';
        }
        final stock = await ref.read(productInsightsDatasourceProvider)
            .stock(companyId: session.companyId, productTypeCode: product.productTypeCode, productCode: product.productCode);
        if (!valid() || !mounted) return 'Enquiry cancelled.';
        await showModalBottomSheet<void>(context: context, useRootNavigator: true, isScrollControlled: true,
          builder: (sheet) => SafeArea(child: SizedBox(
            height: MediaQuery.sizeOf(sheet).height * .55,
            child: Column(children: [
              ListTile(title: Text(product.productTitle), subtitle: Text('Total on hand: ${stock.totalOnHand}')),
              Expanded(child: ListView(children: [
                for (final w in stock.warehouses)
                  ListTile(title: Text(w.description), subtitle: Text(w.code), trailing: Text('${w.onHand}')),
              ])),
              TextButton(onPressed: () => Navigator.pop(sheet), child: const Text('Close')),
            ]),
          )));
        return '${product.productTitle}: ${stock.totalOnHand} total on hand.';
      case VoiceIntent.help:
        return 'Say open stock pick 12, open product and a title, create new stock count, check stock for a product, or add quantity five for an item.';
      default:
        final handler = ref.read(voiceContextRegistryProvider).active;
        if (handler == null) return 'That command is not available on this screen. Open an editable document first.';
        return handler(command, valid);
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(voiceSettingsProvider);
    final auth = ref.watch(authStateProvider);
    ref.listen(voiceSettingsProvider, (_, next) { if (!next.enabled) _cancel(); });
    ref.listen(voiceAccountProvider, (before, after) { if (before != after) _cancel(); });
    final show = settings.enabled && auth is AuthAuthenticated && MediaQuery.viewInsetsOf(context).bottom == 0;
    return Stack(children: [
      widget.child,
      if (show)
        Positioned(right: 14, bottom: MediaQuery.paddingOf(context).bottom + 86,
          child: Semantics(
            label: 'BNext Voice. Hold for two seconds to activate',
            button: true, enabled: !_busy,
            child: GestureDetector(
              onTapDown: (_) { if (!_busy) _hold.forward(from: 0); },
              onTapUp: (_) { if (_hold.isAnimating) _hold.reset(); },
              onTapCancel: _hold.reset,
              onTap: () {
                if (!_busy) ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                    const SnackBar(content: Text('Hold the waveform for two seconds to speak.')));
              },
              child: AnimatedBuilder(animation: _hold, builder: (context, _) => SizedBox(
                width: 64, height: 64,
                child: Stack(alignment: Alignment.center, children: [
                  SizedBox(width: 64, height: 64, child: CircularProgressIndicator(
                    value: _busy ? null : _hold.value, strokeWidth: 3)),
                  Material(
                    elevation: 6, shape: const CircleBorder(),
                    color: Theme.of(context).colorScheme.primary,
                    child: SizedBox(width: 56, height: 56, child: Icon(
                        Icons.graphic_eq_rounded, size: 30, color: Theme.of(context).colorScheme.onPrimary)),
                  ),
                ]),
              )),
            ),
          )),
    ]);
  }
}
