import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../../../core/api/dio_client.dart';
import '../data/quick_add_storage.dart';
import '../data/stock_adjustment_api.dart';
import '../domain/quick_add.dart';

final stockAdjustmentApiProvider = Provider((ref) => StockAdjustmentApi(ref.watch(dioClientProvider)));

typedef QuickAddBranch = ({String companyId, String branchId});

class QuickAddState {
  const QuickAddState({this.pin, this.lastAdded, this.recent = const [], this.hidden = false});

  /// Kept for the next adds, until switched off.
  final QuickAddDoc? pin;

  /// Added to since the app started.
  final QuickAddDoc? lastAdded;

  /// The last few used, latest first.
  final List<QuickAddDoc> recent;

  /// The floating button is put away until the next Quick Add.
  final bool hidden;

  /// What the floating button opens. Null when it is not shown.
  QuickAddDoc? get floating => hidden ? null : pin ?? lastAdded;

  QuickAddState copyWith({
    QuickAddDoc? pin,
    bool clearPin = false,
    QuickAddDoc? lastAdded,
    bool clearLast = false,
    List<QuickAddDoc>? recent,
    bool? hidden,
  }) => QuickAddState(
    pin: clearPin ? null : pin ?? this.pin,
    lastAdded: clearLast ? null : lastAdded ?? this.lastAdded,
    recent: recent ?? this.recent,
    hidden: hidden ?? this.hidden,
  );
}

/// The pinned and recent documents of one branch.
class QuickAddNotifier extends StateNotifier<QuickAddState> {
  QuickAddNotifier(this._branch) : super(const QuickAddState()) {
    ready = _load();
  }

  final QuickAddBranch _branch;
  static const _recentCount = 3;
  /// Null when the device's storage could not be opened.
  QuickAddStorage? _storage;

  /// Completes once what was saved on the device is read.
  late final Future<void> ready;

  Future<void> _load() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final storage = _storage = QuickAddStorage(prefs, '${_branch.companyId}.${_branch.branchId}');
      if (mounted) state = QuickAddState(pin: storage.readPin(), recent: storage.readRecent());
    } catch (_) {
      // Quick Add still works; nothing is remembered.
    }
  }

  QuickAddType get lastType => _storage?.readType() ?? QuickAddType.pick;

  Future<void> rememberType(QuickAddType type) async => _storage?.saveType(type);

  /// Records an add to [doc], keeping it for the next ones when [pin] is on.
  Future<void> added(QuickAddDoc doc, {required bool pin}) async {
    await ready;
    final recent = [doc, ...state.recent.where((d) => !d.isSame(doc.type, doc.docNo))].take(_recentCount).toList();
    // Switched off for the pinned document: it is forgotten.
    final forget = !pin && (state.pin?.isSame(doc.type, doc.docNo) ?? false);
    state = state.copyWith(pin: pin ? doc : null, clearPin: forget, lastAdded: doc, recent: recent, hidden: false);
    await _storage?.saveRecent(recent);
    if (pin || forget) await _storage?.savePin(state.pin);
  }

  /// Any Quick Add brings the floating button back.
  void started() => state = state.copyWith(hidden: false);

  Future<void> forgetPin() async {
    await ready;
    state = state.copyWith(clearPin: true);
    await _storage?.savePin(null);
  }

  /// For a document that is gone or can no longer be changed.
  Future<void> forget(QuickAddDoc doc) async {
    await ready;
    final recent = state.recent.where((d) => !d.isSame(doc.type, doc.docNo)).toList();
    final pinned = state.pin?.isSame(doc.type, doc.docNo) ?? false;
    state = state.copyWith(
      clearPin: pinned,
      clearLast: state.lastAdded?.isSame(doc.type, doc.docNo) ?? false,
      recent: recent,
    );
    await _storage?.saveRecent(recent);
    if (pinned) await _storage?.savePin(null);
  }

  void hide() => state = state.copyWith(hidden: true);
}

final quickAddProvider = StateNotifierProvider.family<QuickAddNotifier, QuickAddState, QuickAddBranch>(
  (ref, branch) => QuickAddNotifier(branch),
);
