import 'package:flutter/material.dart';
import '../../../../app/theme/app_theme.dart';
import '../../../authentication/domain/entities/auth_session.dart';

/// Who is signed in, and where they are working.
class ProfileCard extends StatelessWidget {
  const ProfileCard({super.key, required this.session});

  final AuthSession session;

  @override
  Widget build(BuildContext context) {
    final initials = [
      session.firstName,
      session.lastName,
    ].map((name) => name.trim().characters.firstOrNull ?? '').join().toUpperCase();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        gradient: AppColors.brandGradient,
        borderRadius: BorderRadius.circular(AppRadii.card),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 21,
            backgroundColor: Colors.white24,
            child: Text(
              initials.isEmpty ? '?' : initials,
              style: const TextStyle(color: Colors.white, fontSize: 15, fontWeight: FontWeight.w700),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  session.fullName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 2),
                Text(
                  [
                    session.loginId,
                    session.roleName,
                    session.companyId,
                    session.branchId,
                  ].where((part) => part.isNotEmpty).join(' · '),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: Colors.white, fontSize: 13),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
