import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../app/theme/app_theme.dart';
import '../../core/storage/remembered_warehouse_storage.dart';
import '../../core/widgets/app_error_view.dart';
import '../../features/authentication/domain/entities/company_option.dart';
import '../../features/authentication/presentation/providers/auth_providers.dart';
import '../warehouse/current_warehouse.dart';
import 'app_components.dart';

class CompanySwitcherSheet extends ConsumerStatefulWidget {
  const CompanySwitcherSheet({super.key});

  @override
  ConsumerState<CompanySwitcherSheet> createState() => _CompanySwitcherSheetState();
}

class _CompanySwitcherSheetState extends ConsumerState<CompanySwitcherSheet> {
  String? _switching;
  String? _error;

  Future<void> _switch(CompanyOption company) async {
    if (company.isCurrent) return Navigator.of(context).pop();
    setState(() {
      _switching = company.companyId;
      _error = null;
    });
    try {
      final router = GoRouter.maybeOf(context);
      await ref.read(authStateProvider.notifier).switchCompany(company.companyId);
      // Warehouse codes belong to one company, the saved default included.
      final remembered = await ref.read(rememberedWarehouseStorageProvider.future);
      await remembered.clear();
      ref.read(currentWarehouseProvider.notifier).state = null;
      if (mounted) Navigator.of(context).pop();
      // Open record pages belong to the old company.
      router?.go('/dashboard');
    } catch (error) {
      if (mounted) {
        setState(() {
          _switching = null;
          _error = 'Could not switch: $error';
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = context.tokens;
    final companies = ref.watch(companiesProvider);
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 20, 20, 16),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Switch company', style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 4),
            Text('No sign-out needed.', style: TextStyle(color: t.muted, fontSize: 13)),
            const SizedBox(height: 12),
            if (_error != null) ...[
              BannerCard(tone: AppTone.danger, icon: Icons.error_outline_rounded, title: _error!),
              const SizedBox(height: 12),
            ],
            Flexible(
              child: companies.when(
                loading: () => const Center(heightFactor: 2, child: CircularProgressIndicator()),
                error: (error, _) => AppErrorView(message: '$error', onRetry: () => ref.invalidate(companiesProvider)),
                data: (list) => ListView(
                  shrinkWrap: true,
                  children: [
                    for (final company in list)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: AppCard(
                          selected: company.isCurrent,
                          onTap: _switching == null ? () => _switch(company) : null,
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: t.tint,
                                foregroundColor: t.primary,
                                child: Text(company.name.isEmpty ? '?' : company.name[0].toUpperCase()),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(company.name, style: const TextStyle(fontWeight: FontWeight.w700)),
                                    Text(
                                      '${company.branchId} · ${company.roleName}',
                                      style: TextStyle(color: t.muted, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              if (_switching == company.companyId)
                                const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2))
                              else if (company.isCurrent)
                                Icon(Icons.check_circle_rounded, color: t.primary),
                            ],
                          ),
                        ),
                      ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
