import 'package:flutter/material.dart';
import '../../shared/widgets/app_components.dart';
import '../../shared/widgets/empty_results_view.dart';

class AppErrorView extends StatelessWidget {
  const AppErrorView({
    super.key,
    required this.message,
    required this.onRetry,
    this.title = "Couldn't load this screen",
  });

  final String message;
  final VoidCallback onRetry;
  final String title;

  @override
  Widget build(BuildContext context) {
    return EmptyResultsView(
      icon: Icons.cloud_off_rounded,
      tone: AppTone.danger,
      title: title,
      message: message,
      actions: [
        FilledButton.icon(
          onPressed: onRetry,
          icon: const Icon(Icons.refresh_rounded, size: 20),
          label: const Text('Retry'),
        ),
      ],
    );
  }
}
