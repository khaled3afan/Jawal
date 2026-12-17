import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/product_card.dart';
import '../../data/models/marketplace_models.dart';
import '../../data/repositories/marketplace_repository.dart';

class CatalogPage extends StatefulWidget {
  const CatalogPage({super.key});
  @override
  State<CatalogPage> createState() => _CatalogPageState();
}

class _CatalogPageState extends State<CatalogPage> {
  final _repository = MarketplaceRepository();
  List<CategoryItem> _categories = [];
  List<NearbyProduct> _products = [];
  CategoryItem? _selected;
  bool _loading = true;
  String? _error;

  @override
  void initState() { super.initState(); _loadCategories(); }

  Future<void> _loadCategories() async {
    if (!AppConfig.hasSupabaseConfig) {
      setState(() { _loading = false; _error = 'إعداد الاتصال بقاعدة البيانات غير مكتمل.'; });
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final data = await _repository.getCategories();
      if (!mounted) return;
      setState(() { _categories = data; _loading = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _error = 'تعذر تحميل الأقسام. تحقق من اتصال الإنترنت.'; _loading = false; });
    }
  }

  Future<void> _selectCategory(CategoryItem category) async {
    setState(() { _selected = category; _loading = true; _error = null; _products = []; });
    try {
      final data = await _repository.getProductsByCategory(category.id);
      if (!mounted) return;
      setState(() { _products = data; _loading = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _error = 'تعذر تحميل منتجات هذا القسم.'; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = _selected == null
      ? _categories.where((item) => item.parentId == null).toList()
      : _categories.where((item) => item.parentId == _selected!.id).toList();
    return SafeArea(child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          if (_selected != null) IconButton(onPressed: () => setState(() { _selected = null; _products = []; _error = null; }), icon: const Icon(Icons.arrow_back_rounded)),
          Expanded(child: Text(_selected?.name ?? 'الأقسام', style: const TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: AppTheme.ink))),
        ]),
        const SizedBox(height: 6),
        Text(_selected == null ? 'اختر القسم للوصول إلى المنتجات' : 'المنتجات المتاحة في ' + _selected!.name, style: const TextStyle(color: AppTheme.muted)),
        const SizedBox(height: 18),
        if (_loading)
          const Expanded(child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
        else if (_error != null)
          Expanded(child: Center(child: Column(mainAxisSize: MainAxisSize.min, children: [
            Text(_error!, textAlign: TextAlign.center),
            TextButton(onPressed: _selected == null ? _loadCategories : () => _selectCategory(_selected!), child: const Text('إعادة المحاولة')),
          ])))
        else if (visible.isNotEmpty)
          Expanded(child: GridView.builder(
            itemCount: visible.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.35),
            itemBuilder: (context, index) {
              final item = visible[index];
              return InkWell(
                borderRadius: BorderRadius.circular(19),
                onTap: () {
                  final hasChildren = _categories.any((child) => child.parentId == item.id);
                  if (hasChildren) { setState(() { _selected = item; _products = []; }); }
                  else { _selectCategory(item); }
                },
                child: Container(
                  padding: const EdgeInsets.all(15),
                  decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(19), border: Border.all(color: const Color(0xFFE9EEEA))),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                    const Icon(Icons.devices_other_rounded, color: AppTheme.green, size: 30),
                    Text(item.name, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.ink)),
                  ]),
                ),
              );
            },
          ))
        else if (_selected != null && _products.isNotEmpty)
          Expanded(child: GridView.builder(
            itemCount: _products.length,
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: .68),
            itemBuilder: (context, index) {
              final p = _products[index];
              return ProductCard(product: HomeProduct(id: p.id, name: p.name, categoryId: _selected!.id, brand: p.brand, imageUrl: p.imageUrl, minPriceUsd: p.minPriceUsd, offersCount: p.offersCount));
            },
          ))
        else
          const Expanded(child: Center(child: Text('لا توجد منتجات منشورة في هذا القسم حالياً.', style: TextStyle(color: AppTheme.muted)))),
      ]),
    ));
  }
}
