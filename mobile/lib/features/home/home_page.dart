import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/product_card.dart';
import '../../data/models/marketplace_models.dart';
import '../../data/repositories/marketplace_repository.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});
  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  final _repository = MarketplaceRepository();
  bool _loading = true;
  String? _error;
  List<CategoryItem> _categories = [];
  final Map<int, List<HomeProduct>> _productsByCategory = {};

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    if (!AppConfig.hasSupabaseConfig) {
      setState(() { _loading = false; _error = 'إعداد الاتصال بقاعدة البيانات غير مكتمل.'; });
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final categories = await _repository.getCategories();
      final roots = categories.where((item) => item.parentId == null).take(4).toList();
      final results = await Future.wait(roots.map((item) => _repository.getHomepageProducts(categoryIds: [item.id], limit: 4)));
      if (!mounted) return;
      setState(() {
        _categories = categories;
        _productsByCategory..clear()..addEntries(List.generate(roots.length, (i) => MapEntry(roots[i].id, results[i])));
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() { _error = 'تعذر تحميل بيانات المتجر حالياً. تحقق من اتصال الإنترنت ثم أعد المحاولة.'; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final roots = _categories.where((item) => item.parentId == null).take(4).toList();
    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _load,
        child: CustomScrollView(physics: const AlwaysScrollableScrollPhysics(), slivers: [
          SliverPadding(padding: const EdgeInsets.fromLTRB(20, 14, 20, 8), sliver: SliverToBoxAdapter(
            child: Row(children: [
              Container(width: 46, height: 46, decoration: BoxDecoration(color: AppTheme.green, borderRadius: BorderRadius.circular(15)), child: const Icon(Icons.phone_android_rounded, color: Colors.white, size: 27)),
              const SizedBox(width: 11),
              const Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('جوال سوريا', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, color: AppTheme.ink)),
                Text('قارن الأسعار وابحث عن متجرك', style: TextStyle(fontSize: 12, color: AppTheme.muted)),
              ])),
              IconButton(onPressed: () {}, icon: const Icon(Icons.notifications_none_rounded), style: IconButton.styleFrom(backgroundColor: Colors.white, foregroundColor: AppTheme.ink)),
            ]),
          )),
          const SliverPadding(padding: EdgeInsets.fromLTRB(20, 10, 20, 12), sliver: SliverToBoxAdapter(child: TextField(
            textInputAction: TextInputAction.search,
            decoration: InputDecoration(hintText: 'ابحث عن هاتف أو إكسسوار...', prefixIcon: Icon(Icons.search_rounded), suffixIcon: Icon(Icons.tune_rounded)),
          ))),
          SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 20), sliver: SliverToBoxAdapter(child: Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(22), gradient: const LinearGradient(colors: [Color(0xFF146B3D), Color(0xFF24985B)], begin: Alignment.topRight, end: Alignment.bottomLeft)),
            child: const Row(children: [
              Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text('كل الخيارات أمامك', style: TextStyle(color: Colors.white, fontSize: 19, fontWeight: FontWeight.bold)),
                SizedBox(height: 7),
                Text('اكتشف الأجهزة وقارن عروض المتاجر السورية', style: TextStyle(color: Colors.white, height: 1.5)),
              ])),
              SizedBox(width: 8),
              Icon(Icons.phone_iphone_rounded, color: Colors.white, size: 54),
            ]),
          ))),
          const SliverPadding(padding: EdgeInsets.fromLTRB(20, 24, 20, 12), sliver: SliverToBoxAdapter(child: _SectionHeading(title: 'تصفح الأقسام'))),
          if (_loading && _categories.isEmpty)
            const SliverToBoxAdapter(child: _LoadingLine())
          else if (roots.isNotEmpty)
            SliverPadding(padding: const EdgeInsets.symmetric(horizontal: 20), sliver: SliverGrid(
              delegate: SliverChildBuilderDelegate((context, index) => _CategoryTile(title: roots[index].name), childCount: roots.length),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 10, crossAxisSpacing: 10, childAspectRatio: 2.65),
            ))
          else if (!_loading)
            const SliverToBoxAdapter(child: _EmptyLine(text: 'لا توجد أقسام منشورة حالياً.')),
          if (_loading)
            const SliverToBoxAdapter(child: _LoadingLine())
          else if (_error != null)
            SliverToBoxAdapter(child: _ErrorLine(message: _error!, onRetry: _load))
          else
            ...roots.where((c) => (_productsByCategory[c.id] ?? []).isNotEmpty).map((category) => SliverMainAxisGroup(slivers: [
              SliverPadding(padding: const EdgeInsets.fromLTRB(20, 25, 20, 12), sliver: SliverToBoxAdapter(child: _SectionHeading(title: category.name))),
              SliverToBoxAdapter(child: SizedBox(height: 238, child: ListView.separated(
                padding: const EdgeInsets.symmetric(horizontal: 20), scrollDirection: Axis.horizontal,
                itemCount: _productsByCategory[category.id]!.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, index) => ProductCard(product: _productsByCategory[category.id]![index]),
              ))),
            ])),
          if (!_loading && _error == null && _productsByCategory.values.every((items) => items.isEmpty))
            const SliverToBoxAdapter(child: Padding(padding: EdgeInsets.all(24), child: _EmptyLine(text: 'لا توجد منتجات منشورة للعرض حالياً.'))),
          const SliverToBoxAdapter(child: SizedBox(height: 24)),
        ]),
      ),
    );
  }
}

class _SectionHeading extends StatelessWidget {
  const _SectionHeading({required this.title});
  final String title;
  @override
  Widget build(BuildContext context) => Row(children: [
    Expanded(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppTheme.ink))),
    const Text('عرض الكل', style: TextStyle(color: AppTheme.green, fontWeight: FontWeight.w600)),
  ]);
}
class _CategoryTile extends StatelessWidget {
  const _CategoryTile({required this.title});
  final String title;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 12),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(17), border: Border.all(color: const Color(0xFFE9EEEA))),
    child: Row(children: [
      Container(width: 39, height: 39, decoration: BoxDecoration(color: const Color(0xFFEAF5EE), borderRadius: BorderRadius.circular(12)), child: const Icon(Icons.devices_rounded, color: AppTheme.green, size: 21)),
      const SizedBox(width: 9),
      Expanded(child: Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.ink))),
      const Icon(Icons.chevron_left_rounded, size: 18, color: AppTheme.muted),
    ]),
  );
}
class _LoadingLine extends StatelessWidget {
  const _LoadingLine();
  @override
  Widget build(BuildContext context) => const Padding(padding: EdgeInsets.all(22), child: Center(child: CircularProgressIndicator(strokeWidth: 2)));
}
class _EmptyLine extends StatelessWidget {
  const _EmptyLine({required this.text});
  final String text;
  @override
  Widget build(BuildContext context) => Center(child: Padding(padding: const EdgeInsets.all(18), child: Text(text, textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.muted))));
}
class _ErrorLine extends StatelessWidget {
  const _ErrorLine({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Column(children: [
    _EmptyLine(text: message),
    TextButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh), label: const Text('إعادة المحاولة')),
  ]);
}
