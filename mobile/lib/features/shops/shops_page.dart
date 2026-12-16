import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class ShopsPage extends StatelessWidget {
  const ShopsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('المتاجر',
                style: TextStyle(
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                    color: AppTheme.ink)),
            const SizedBox(height: 6),
            const Text('اعثر على المتاجر واعرف مواقعها',
                style: TextStyle(color: AppTheme.muted)),
            const SizedBox(height: 18),
            const TextField(
              decoration: InputDecoration(
                hintText: 'ابحث باسم المتجر أو المنطقة',
                prefixIcon: Icon(Icons.search_rounded),
              ),
            ),
            const SizedBox(height: 16),
            Expanded(
              child: Center(
                child: Container(
                  padding: const EdgeInsets.all(22),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFFE9EEEA)),
                  ),
                  child: const Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.store_mall_directory_outlined,
                          size: 42, color: AppTheme.green),
                      SizedBox(height: 12),
                      Text('دليل المتاجر',
                          style: TextStyle(
                              fontSize: 17, fontWeight: FontWeight.bold)),
                      SizedBox(height: 6),
                      Text(
                        'سيتم عرض المتاجر النشطة مرتبة حسب قربها، دون إخفاء المتاجر الأبعد.',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppTheme.muted, height: 1.5),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
