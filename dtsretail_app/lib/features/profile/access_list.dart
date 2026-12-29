import 'package:flutter/material.dart';
import '../../app/theme/app_theme.dart';
import '../../shared/widgets/grouped_list.dart';
import 'profile_api.dart';

String _title(String text) => text
    .toLowerCase()
    .split(RegExp(r'[_\s]+'))
    .where((w) => w.isNotEmpty)
    .map((w) => '${w[0].toUpperCase()}${w.substring(1)}')
    .join(' ');

/// Permissions grouped by the screen they belong to, read-only.
class AccessList extends StatelessWidget {
  const AccessList({super.key, required this.permissions, required this.catalog, this.limit});

  final Iterable<String> permissions;
  final Map<String, PermissionInfo> catalog;

  /// Shows only this many screens; the rest are counted in the heading.
  final int? limit;

  /// Screen name to the things allowed there, sorted.
  static Map<String, List<String>> group(Iterable<String> permissions, Map<String, PermissionInfo> catalog) {
    final groups = <String, Set<String>>{};
    for (final code in permissions) {
      final info = catalog[code];
      final resource = info?.resource ?? 'Other';
      final action = info == null ? _title(code) : (info.action.isEmpty ? info.name : _title(info.action));
      groups.putIfAbsent(resource, () => {}).add(action);
    }
    final names = groups.keys.toList()..sort((a, b) => a == 'Other' ? 1 : (b == 'Other' ? -1 : a.compareTo(b)));
    return {for (final name in names) name: (groups[name]!.toList()..sort())};
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final groups = group(permissions, catalog).entries.toList();
    if (groups.isEmpty) {
      return Padding(
        padding: const EdgeInsets.all(14),
        child: Text('No permissions yet.', style: TextStyle(color: t.muted)),
      );
    }
    final shown = limit == null ? groups : groups.take(limit!).toList();
    return GroupedRows(
      itemCount: shown.length,
      itemBuilder: (context, index, place) {
        final entry = shown[index];
        return GroupedRow(
          first: place.first,
          last: place.last,
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Icon(Icons.verified_user_outlined, size: 18, color: t.primary),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 4,
                child: Text(entry.key, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 6,
                child: Wrap(
                  alignment: WrapAlignment.end,
                  spacing: 4,
                  runSpacing: 4,
                  children: [
                    for (final action in entry.value)
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(color: t.bg, borderRadius: BorderRadius.circular(6)),
                        child: Text(
                          action,
                          style: TextStyle(color: t.muted, fontSize: 12, fontWeight: FontWeight.w600),
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}
