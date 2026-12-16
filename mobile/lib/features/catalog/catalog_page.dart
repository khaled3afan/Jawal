import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class CatalogPage extends StatelessWidget {
  const CatalogPage({super.key});

  @override
  Widget build(BuildContext context) {
    const categories = [
      ('هواتف ذكية', Icons.phone_android_rounded),
      ('أجهزة لوحية', Icons.tablet_android_rounded),
      ('ساعات ذكية', Icons.watch_rounded),
      ('سماعات', Icons.headphones_rounded),
      ('شواحن وبطاريات', Icons.battery_charging_full_rounded),
      ('أغطية وحماية', Icons.shield_outlined),
      ('كابلات وملحقات', Icons.cable_rounded),
      ('إكسسوارات أخرى', Icons.devices_other_rounded),
    ];

    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('الأقسام',
                style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink)),
            const SizedBox(height: 6),
            const Text('اختر القسم للوصول إلى المنتجات',
                style: TextStyle(color: AppTheme.muted)),
            const SizedBox(height: 20),
            Expanded(
              child: GridView.builder(
                itemCount: categories.length,
                gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: 2,
                  mainAxisSpacing: 12,
                  crossAxisSpacing: 12,
                  childAspectRatio: 1.35,
                ),
                itemBuilder: (context, index) {
                  final item = categories[index];
                  return Container(
                    padding: const EdgeInsets.all(15),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(19),
                      border: Border.all(color: const Color(0xFFE9EEEA)),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Icon(item.$2, color: AppTheme.green, size: 30),
                        Text(item.$1,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                color: AppTheme.ink)),
                      ],
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
