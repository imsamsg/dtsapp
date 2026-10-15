import 'package:flutter/material.dart';
import 'app_components.dart';

class InfoSectionCard extends StatelessWidget {
  const InfoSectionCard({super.key, required this.title, required this.rows});

  final String title;
  final List<(String, String)> rows;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: Theme.of(context).textTheme.titleSmall),
          const SizedBox(height: 6),
          for (final (label, value) in rows) KeyValueRow(label, value),
        ],
      ),
    );
  }
}
