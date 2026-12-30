import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../app/theme/app_theme.dart';
import 'guided_tour_storage.dart';
import 'tour_targets.dart';

class TourStep {
  const TourStep(this.target, this.title, this.body);

  final TourTargetId target;
  final String title;
  final String body;
}

const tourSteps = [
  TourStep(
    TourTargetId.menu,
    'Menu',
    'Open every page from here: stock counts, picks, receiving, POS shifts and settings.',
  ),
  TourStep(
    TourTargetId.workspace,
    'Company and warehouse',
    'Switch company or pick a warehouse. Every page then shows figures for that choice.',
  ),
  TourStep(
    TourTargetId.serverStatus,
    'Server status',
    'A green dot on your picture means you are connected; red means the server is down and the app keeps retrying. The menu shows it too.',
  ),
  TourStep(
    TourTargetId.alerts,
    'Alerts',
    'Shift opened and closed alerts land here. They also come to your phone, even with the app closed.',
  ),
  TourStep(TourTargetId.scan, 'Scan', 'Scan a barcode from any page to find a product or count stock.'),
];

/// Wraps the overview: offers the tour on the first visit, and again whenever
/// Settings asks for it.
class GuidedTourHost extends ConsumerStatefulWidget {
  const GuidedTourHost({super.key, required this.child, this.afterFirstVisit});

  final Widget child;

  /// Runs once per visit, when the first-visit tour is closed or was done before.
  final VoidCallback? afterFirstVisit;

  @override
  ConsumerState<GuidedTourHost> createState() => _GuidedTourHostState();
}

class _GuidedTourHostState extends ConsumerState<GuidedTourHost> {
  OverlayEntry? _entry;
  bool _checked = false;
  bool _firstVisit = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _offerOnFirstVisit());
  }

  Future<void> _offerOnFirstVisit() async {
    if (_checked) return;
    _checked = true;
    try {
      final storage = await ref.read(guidedTourStorageProvider.future);
      if (!mounted) return;
      if (!storage.isDone) _show(welcome: true);
      _firstVisit = _entry != null;
      if (!_firstVisit) widget.afterFirstVisit?.call();
    } catch (error) {
      // No saved settings on this device yet: never block the overview.
      debugPrint('Guided tour not offered: $error');
    }
  }

  void _show({required bool welcome}) {
    if (_entry != null || !mounted) return;
    final steps = [
      for (final step in tourSteps)
        if (TourTargets.keys[step.target]!.currentContext != null) step,
    ];
    if (steps.isEmpty) return;
    _entry = OverlayEntry(
      builder: (_) => GuidedTourOverlay(steps: steps, startWithWelcome: welcome, onFinished: _finish),
    );
    Overlay.of(context, rootOverlay: true).insert(_entry!);
  }

  Future<void> _finish() async {
    _entry?.remove();
    _entry = null;
    try {
      await (await ref.read(guidedTourStorageProvider.future)).markDone();
    } catch (error) {
      debugPrint('Guided tour not saved: $error');
    }
    if (!_firstVisit || !mounted) return;
    _firstVisit = false;
    widget.afterFirstVisit?.call();
  }

  @override
  void dispose() {
    _entry?.remove();
    _entry = null;
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<int>(guidedTourRequestProvider, (previous, next) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _show(welcome: false));
    });
    return widget.child;
  }
}

/// Dims the screen, cuts a hole round one control and explains it.
class GuidedTourOverlay extends StatefulWidget {
  const GuidedTourOverlay({super.key, required this.steps, required this.onFinished, this.startWithWelcome = true});

  final List<TourStep> steps;
  final bool startWithWelcome;
  final VoidCallback onFinished;

  @override
  State<GuidedTourOverlay> createState() => _GuidedTourOverlayState();
}

class _GuidedTourOverlayState extends State<GuidedTourOverlay> {
  late int _index = widget.startWithWelcome ? -1 : 0;

  void _next() {
    if (_index >= widget.steps.length - 1) {
      widget.onFinished();
    } else {
      setState(() => _index++);
    }
  }

  Rect? _targetRect(BuildContext overlayContext) {
    final target = TourTargets.keys[widget.steps[_index].target]!.currentContext;
    final box = target?.findRenderObject() as RenderBox?;
    final overlayBox = overlayContext.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize || overlayBox == null) return null;
    final origin = box.localToGlobal(Offset.zero, ancestor: overlayBox);
    return (origin & box.size).inflate(6);
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Material(
      type: MaterialType.transparency,
      child: LayoutBuilder(
        builder: (context, constraints) {
          if (_index < 0) {
            return Stack(
              children: [
                const Positioned.fill(child: ColoredBox(color: Color(0xB30A0C1E))),
                Center(
                  child: _WelcomeCard(onStart: () => setState(() => _index = 0), onLater: widget.onFinished),
                ),
              ],
            );
          }
          final step = widget.steps[_index];
          final hole = _targetRect(context);
          final size = constraints.biggest;
          final below = hole == null || hole.center.dy < size.height / 2;
          final cardWidth = size.width - 32 > 420 ? 420.0 : size.width - 32;
          final cardLeft = hole == null
              ? (size.width - cardWidth) / 2
              : (hole.center.dx - cardWidth / 2).clamp(16.0, size.width - cardWidth - 16);
          return Stack(
            children: [
              Positioned.fill(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {},
                  child: CustomPaint(painter: _HolePainter(hole)),
                ),
              ),
              Positioned(
                left: cardLeft,
                width: cardWidth,
                top: below ? (hole?.bottom ?? size.height / 3) + 14 : null,
                bottom: below ? null : size.height - hole.top + 14,
                child: _StepCard(
                  key: ValueKey(_index),
                  label: 'STEP ${_index + 1} OF ${widget.steps.length}',
                  title: step.title,
                  body: step.body,
                  last: _index == widget.steps.length - 1,
                  onNext: _next,
                  onSkip: widget.onFinished,
                  accent: t.primary,
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

class _HolePainter extends CustomPainter {
  _HolePainter(this.hole);

  final Rect? hole;

  @override
  void paint(Canvas canvas, Size size) {
    final dim = Path()..addRect(Offset.zero & size);
    if (hole != null) {
      final r = RRect.fromRectAndRadius(hole!, const Radius.circular(14));
      canvas.drawPath(
        Path.combine(PathOperation.difference, dim, Path()..addRRect(r)),
        Paint()..color = const Color(0x990A0C1E),
      );
      canvas.drawRRect(
        r,
        Paint()
          ..color = Colors.white
          ..style = PaintingStyle.stroke
          ..strokeWidth = 2.5,
      );
    } else {
      canvas.drawPath(dim, Paint()..color = const Color(0x990A0C1E));
    }
  }

  @override
  bool shouldRepaint(_HolePainter oldDelegate) => oldDelegate.hole != hole;
}

class _WelcomeCard extends StatelessWidget {
  const _WelcomeCard({required this.onStart, required this.onLater});

  final VoidCallback onStart;
  final VoidCallback onLater;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      key: const Key('guided_tour_welcome'),
      width: 352,
      margin: const EdgeInsets.all(24),
      padding: const EdgeInsets.fromLTRB(24, 28, 24, 20),
      decoration: BoxDecoration(color: t.surface, borderRadius: BorderRadius.circular(22)),
      // Scrolls on a phone held sideways.
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('assets/images/bnext_logo.png', width: 56, height: 56),
            const SizedBox(height: 16),
            Text('Welcome to DTS Retail', style: Theme.of(context).textTheme.titleLarge, textAlign: TextAlign.center),
            const SizedBox(height: 8),
            Text(
              'A quick tour of the main buttons.\nIt takes about 30 seconds.',
              textAlign: TextAlign.center,
              style: TextStyle(color: t.muted, fontSize: 14, height: 1.5),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: FilledButton(
                key: const Key('guided_tour_start'),
                onPressed: onStart,
                child: const Text('Show me around'),
              ),
            ),
            const SizedBox(height: 4),
            TextButton(key: const Key('guided_tour_later'), onPressed: onLater, child: const Text('Maybe later')),
            const SizedBox(height: 4),
            Text('You can start it again from Settings.', style: TextStyle(color: t.muted, fontSize: 12)),
          ],
        ),
      ),
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({
    super.key,
    required this.label,
    required this.title,
    required this.body,
    required this.last,
    required this.onNext,
    required this.onSkip,
    required this.accent,
  });

  final String label;
  final String title;
  final String body;
  final bool last;
  final VoidCallback onNext;
  final VoidCallback onSkip;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 14),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: const [BoxShadow(color: Color(0x33000000), blurRadius: 24, offset: Offset(0, 8))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(
            label,
            style: TextStyle(color: accent, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.4),
          ),
          const SizedBox(height: 4),
          Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 6),
          Text(body, style: TextStyle(color: t.muted, fontSize: 14, height: 1.45)),
          const SizedBox(height: 14),
          Row(
            children: [
              if (!last)
                TextButton(key: const Key('guided_tour_skip'), onPressed: onSkip, child: const Text('Skip tour')),
              const Spacer(),
              SizedBox(
                width: 112,
                child: FilledButton(
                  key: const Key('guided_tour_next'),
                  onPressed: onNext,
                  child: Text(last ? 'Done' : 'Next'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}
