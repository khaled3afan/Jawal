class CategoryItem {
  const CategoryItem({required this.id, required this.name, required this.sortOrder, this.parentId, this.slug = ''});
  final int id;
  final String name;
  final int? parentId;
  final String slug;
  final int sortOrder;
  factory CategoryItem.fromMap(Map<String, dynamic> map) => CategoryItem(
    id: (map['id'] as num).toInt(), name: map['name_ar'] as String? ?? 'قسم',
    parentId: (map['parent_id'] as num?)?.toInt(), slug: map['slug'] as String? ?? '',
    sortOrder: (map['sort_order'] as num?)?.toInt() ?? 0,
  );
}

class HomeProduct {
  const HomeProduct({required this.id, required this.name, required this.categoryId, this.model, this.brand, this.categoryName, this.imageUrl, this.minPriceUsd, this.offersCount = 0});
  final String id, name;
  final String? model, brand, categoryName, imageUrl;
  final int categoryId, offersCount;
  final num? minPriceUsd;
  factory HomeProduct.fromMap(Map<String, dynamic> map) => HomeProduct(
    id: map['product_id'] as String, name: map['name'] as String? ?? 'منتج',
    model: map['model'] as String?, brand: map['brand_name'] as String?,
    categoryId: (map['category_id'] as num).toInt(), categoryName: map['category_name'] as String?,
    imageUrl: map['image_url'] as String?, minPriceUsd: map['min_price_usd'] as num?,
    offersCount: (map['offers_count'] as num?)?.toInt() ?? 0,
  );
}

class NearbyProduct {
  const NearbyProduct({required this.id, required this.name, this.brand, this.imageUrl, this.minPriceUsd, this.offersCount = 0});
  final String id, name;
  final String? brand, imageUrl;
  final num? minPriceUsd;
  final int offersCount;
  factory NearbyProduct.fromMap(Map<String, dynamic> map) => NearbyProduct(
    id: map['product_id'] as String, name: map['name'] as String? ?? 'منتج',
    brand: map['brand_name'] as String?, imageUrl: map['image_url'] as String?,
    minPriceUsd: map['min_price_usd'] as num?, offersCount: (map['offers_count'] as num?)?.toInt() ?? 0,
  );
}

class ShopItem {
  const ShopItem({required this.id, required this.name, this.description, this.address, this.city, this.area, this.governorate, this.logoUrl, this.phone, this.whatsapp, this.distanceKm, this.isVerified = false});
  final String id, name;
  final String? description, address, city, area, governorate, logoUrl, phone, whatsapp;
  final num? distanceKm;
  final bool isVerified;
  String get location => [area, city, governorate].where((v) => v != null && v.trim().isNotEmpty).join('، ');
  factory ShopItem.fromMap(Map<String, dynamic> map) => ShopItem(
    id: map['shop_id'] as String, name: map['name'] as String? ?? 'متجر',
    description: map['description'] as String?, address: map['address'] as String?,
    city: map['city'] as String?, area: map['area'] as String?,
    governorate: map['governorate_name'] as String?, logoUrl: map['logo_url'] as String?,
    phone: map['phone'] as String?, whatsapp: map['whatsapp'] as String?,
    distanceKm: map['distance_km'] as num?, isVerified: map['is_verified'] as bool? ?? false,
  );
}
