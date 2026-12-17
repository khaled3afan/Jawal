import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class ProfilePage extends StatelessWidget {
  const ProfilePage({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('حسابي',
                style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink)),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: const Color(0xFFE9EEEA)),
              ),
              child: const Row(
                children: [
                  CircleAvatar(
                    radius: 25,
                    backgroundColor: Color(0xFFEAF5EE),
                    child: Icon(Icons.person_outline_rounded,
                        color: AppTheme.green, size: 28),
                  ),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('مرحباً بك',
                            style: TextStyle(
                                fontWeight: FontWeight.bold, fontSize: 16)),
                        SizedBox(height: 4),
                        Text('سجّل الدخول لمتابعة طلباتك',
                            style: TextStyle(color: AppTheme.muted)),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_left_rounded, color: AppTheme.muted),
                ],
              ),
            ),
            const SizedBox(height: 14),
            const _ProfileItem(
                icon: Icons.receipt_long_outlined, title: 'طلباتي'),
            const _ProfileItem(
                icon: Icons.location_on_outlined, title: 'موقعي وعملة العرض'),
            const _ProfileItem(
                icon: Icons.favorite_border_rounded, title: 'المفضلة'),
            const _ProfileItem(
                icon: Icons.storefront_outlined, title: 'تسجيل متجر'),
            const _ProfileItem(
                icon: Icons.settings_outlined, title: 'الإعدادات'),
          ],
        ),
      ),
    );
  }
}

class _ProfileItem extends StatelessWidget {
  const _ProfileItem({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(15),
          side: const BorderSide(color: Color(0xFFE9EEEA)),
        ),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          leading: Icon(icon, color: AppTheme.green),
          title: Text(title,
              style: const TextStyle(
                  fontWeight: FontWeight.w600, color: AppTheme.ink)),
          trailing:
              const Icon(Icons.chevron_left_rounded, color: AppTheme.muted),
          onTap: () {},
        ),
      ),
    );
  }
}
