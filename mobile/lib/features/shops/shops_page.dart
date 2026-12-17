import 'package:flutter/material.dart';
import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../data/models/marketplace_models.dart';
import '../../data/repositories/marketplace_repository.dart';

class ShopsPage extends StatefulWidget {
  const ShopsPage({super.key});
  @override
  State<ShopsPage> createState() => _ShopsPageState();
}

class _ShopsPageState extends State<ShopsPage> {
  final _repository = MarketplaceRepository();
  final _searchController = TextEditingController();
  List<ShopItem> _shops = [];
  bool _loading = true;
  String? _error;
  String _query = '';

  @override
  void initState() { super.initState(); _load(); }
  @override
  void dispose() { _searchController.dispose(); super.dispose(); }

  Future<void> _load() async {
    if (!AppConfig.hasSupabaseConfig) {
      setState(() { _loading = false; _error = 'إعداد الاتصال بقاعدة البيانات غير مكتمل.'; });
      return;
    }
    setState(() { _loading = true; _error = null; });
    try {
      final data = await _repository.getShops();
      if (!mounted) return;
      setState(() { _shops = data; _loading = false; });
    } catch (_) {
      if (!mounted) return;
      setState(() { _error = 'تعذر تحميل المتاجر. تحقق من اتصال الإنترنت.'; _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    final shops = _shops.where((shop) => ('${shop.name} ${shop.location} ${shop.address ?? ''}').toLowerCase().contains(_query.toLowerCase())).toList();
    return SafeArea(child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('المتاجر', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800, color: AppTheme.ink)),
        const SizedBox(height: 6),
        const Text('اعثر على المتاجر واعرف مواقعها', style: TextStyle(color: AppTheme.muted)),
        const SizedBox(height: 18),
        TextField(
          controller: _searchController,
          onChanged: (value) => setState(() => _query = value),
          decoration: InputDecoration(
            hintText: 'ابحث باسم المتجر أو المنطقة',
            prefixIcon: const Icon(Icons.search_rounded),
            suffixIcon: _query.isEmpty ? null : IconButton(onPressed: () { _searchController.clear(); setState(() => _query = ''); }, icon: const Icon(Icons.close_rounded)),
          ),
        ),
        const SizedBox(height: 16),
        Expanded(child: _loading
          ? const Center(child: CircularProgressIndicator(strokeWidth: 2))
          : _error != null
            ? Center(child: Column(mainAxisSize: MainAxisSize.min, children: [Text(_error!, textAlign: TextAlign.center), TextButton.icon(onPressed: _load, icon: const Icon(Icons.refresh), label: const Text('إعادة المحاولة'))]))
            : shops.isEmpty
              ? Center(child: Text(_query.isEmpty ? 'لا توجد متاجر نشطة للعرض حالياً.' : 'لم نعثر على متاجر تطابق البحث.', textAlign: TextAlign.center, style: const TextStyle(color: AppTheme.muted)))
              : RefreshIndicator(onRefresh: _load, child: ListView.separated(
                  physics: const AlwaysScrollableScrollPhysics(),
                  itemCount: shops.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 10),
                  itemBuilder: (context, index) => _ShopCard(shop: shops[index]),
                )),
        ),
      ]),
    ));
  }
}

class _ShopCard extends StatelessWidget {
  const _ShopCard({required this.shop});
  final ShopItem shop;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE9EEEA))),
    child: Row(children: [
      ClipRRect(borderRadius: BorderRadius.circular(14), child: SizedBox(width: 58, height: 58,
        child: shop.logoUrl == null || shop.logoUrl!.isEmpty
          ? const ColoredBox(color: Color(0xFFEAF5EE), child: Icon(Icons.storefront_rounded, color: AppTheme.green, size: 28))
          : Image.network(shop.logoUrl!, fit: BoxFit.cover, errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFFEAF5EE), child: Icon(Icons.storefront_rounded, color: AppTheme.green))),
      )),
      const SizedBox(width: 12),
      Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(shop.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w800, color: AppTheme.ink))),
          if (shop.isVerified) const Icon(Icons.verified_rounded, size: 17, color: AppTheme.green),
        ]),
        if (shop.location.isNotEmpty) ...[const SizedBox(height: 5), Text(shop.location, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppTheme.muted))],
        if (shop.address != null && shop.address!.isNotEmpty) ...[const SizedBox(height: 3), Text(shop.address!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: AppTheme.muted))],
        if (shop.distanceKm != null) ...[const SizedBox(height: 4), Text('يبعد ' + shop.distanceKm!.toStringAsFixed(1) + ' كم', style: const TextStyle(fontSize: 11, color: AppTheme.green, fontWeight: FontWeight.w600))],
      ])),
    ]),
  );
}
