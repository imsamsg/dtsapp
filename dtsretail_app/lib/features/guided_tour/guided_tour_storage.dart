import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Whether this phone has finished or skipped the guided tour.
class GuidedTourStorage {
  GuidedTourStorage(this._prefs);

  final SharedPreferences _prefs;

  /// Raise the number when the tour changes enough to show it again.
  static const _key = 'guided_tour_done_v1';

  bool get isDone => _prefs.getBool(_key) ?? false;

  Future<void> markDone() => _prefs.setBool(_key, true);
}

final guidedTourStorageProvider = FutureProvider<GuidedTourStorage>(
  (ref) async => GuidedTourStorage(await SharedPreferences.getInstance()),
);

/// Bumped by "Take the tour again" in Settings; the overview starts the tour
/// when it changes.
final guidedTourRequestProvider = StateProvider<int>((ref) => 0);
