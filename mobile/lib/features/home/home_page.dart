import 'package:flutter/material.dart';

import '../../core/theme/app_theme.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      child: CustomScrollView(
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 8),
            sliver: SliverToBoxAdapter(
              child: Row(
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: AppTheme.green,
                      borderRadius: BorderRadius.circular(15),
                    ),
                    child: const Icon(Icons.phone_android_rounded,
                        color: Colors.white, size: 27),
                  ),
                  const SizedBox(width: 11),
                  const Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('جوال سوريا',
                            style: TextStyle(
                                fontSize: 21,
                                fontWeight: FontWeight.w800,
                                color: AppTheme.ink)),
                        Text('قارن الأسعار وابحث عن متجرك',
                            style: TextStyle(
                                fontSize: 12, color: AppTheme.muted)),
                      ],
                    ),
                  ),
                  IconButton(
                    onPressed: () {},
                    icon: const Icon(Icons.notifications_none_rounded),
                    style: IconButton.styleFrom(
                      backgroundColor: Colors.white,
                      foregroundColor: AppTheme.ink,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
            sliver: SliverToBoxAdapter(
              child: TextField(
                textInputAction: TextInputAction.search,
                decoration: const InputDecoration(
                  hintText: 'ابحث عن هاتف أو إكسسوار...',
                  prefixIcon: Icon(Icons.search_rounded),
                  suffixIcon: Icon(Icons.tune_rounded),
                ),
              ),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(22),
                  gradient: const LinearGradient(
                    colors: [Color(0xFF146B3D), Color(0xFF24985B)],
                    begin: Alignment.topRight,
                    end: Alignment.bottomLeft,
                  ),
                ),
                child: const Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('كل الخيارات أمامك',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 19,
                                  fontWeight: FontWeight.bold)),
                          SizedBox(height: 7),
                          Text('اكتشف الأجهزة وقارن عروض المتاجر السورية',
                              style: TextStyle(
                                  color: Colors.white, height: 1.5)),
                        ],
                      ),
                    ),
                    SizedBox(width: 8),
                    Icon(Icons.phone_iphone_rounded,
                        color: Colors.white, size: 54),
                  ],
                ),
              ),
            ),
          ),
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(20, 24, 20, 12),
            sliver: SliverToBoxAdapter(
              child: _SectionHeading(title: 'تصفح الأقسام', action: 'عرض الكل'),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            sliver: SliverGrid(
              delegate: SliverChildListDelegate(const [
                _CategoryTile(icon: Icons.phone_iphone_rounded, title: 'هواتف'),
                _CategoryTile(icon: Icons.headphones_rounded, title: 'سماعات'),
                _CategoryTile(icon: Icons.charging_station_rounded, title: 'شواحن'),
                _CategoryTile(icon: Icons.cable_rounded, title: 'كابلات'),
              ]),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                mainAxisSpacing: 10,
                crossAxisSpacing: 10,
                childAspectRatio: 2.65,
              ),
            ),
          ),
          const SliverPadding(
            padding: EdgeInsets.fromLTRB(20, 25, 20, 12),
            sliver: SliverToBoxAdapter(
              child: _SectionHeading(
                  title: 'أجهزة تستحق المشاهدة', action: 'المزيد'),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
            sliver: SliverToBoxAdapter(
              child: Container(
                padding: const EdgeInsets.all(18),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: const Color(0xFFE9EEEA)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.inventory_2_outlined,
                        size: 30, color: AppTheme.muted),
                    SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        'ستظهر هنا المنتجات المعتمدة وعروض المتاجر عند ربط التطبيق بقاعدة البيانات.',
                        style: TextStyle(color: AppTheme.muted, height: 1.5),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title, required this.action});
  final String title;
  final String action;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(title,
              style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: AppTheme.ink)),
        ),
        Text(action,
            style: const TextStyle(
                color: AppTheme.green, fontWeight: FontWeight.w600)),
      ],
    );
  }
}

class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.icon, required this.title});
  final IconData icon;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: const Color(0xFFE9EEEA)),
      ),
      child: Row(
        children: [
          Container(
            width: 39,
            height: 39,
            decoration: BoxDecoration(
              color: const Color(0xFFEAF5EE),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppTheme.green, size: 21),
          ),
          const SizedBox(width: 9),
          Expanded(
            child: Text(title,
                style: const TextStyle(
                    fontWeight: FontWeight.w700, color: AppTheme.ink)),
          ),
          const Icon(Icons.chevron_left_rounded,
              size: 18, color: AppTheme.muted),
        ],
      ),
    );
  }
}
