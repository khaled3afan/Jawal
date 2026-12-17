import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/marketplace_models.dart';

class MarketplaceRepository {
  SupabaseClient get _client => Supabase.instance.client;

  Future<List<CategoryItem>> getCategories() async {
    final rows = await _client.from('categories').select('id,parent_id,name_ar,slug,sort_order').order('sort_order').order('name_ar');
    return rows.map((row) => CategoryItem.fromMap(row)).toList();
  }

  Future<List<HomeProduct>> getHomepageProducts({required List<int> categoryIds, int limit = 12}) async {
    if (categoryIds.isEmpty) return [];
    final rows = await _client.rpc('get_homepage_products', params: {
      'p_category_ids': categoryIds, 'p_limit': limit.clamp(1, 12),
    });
    return (rows as List).map((row) => HomeProduct.fromMap(Map<String, dynamic>.from(row))).toList();
  }

  Future<List<NearbyProduct>> getProductsByCategory(int categoryId, {int limit = 24, int offset = 0}) async {
    final rows = await _client.rpc('get_nearby_products', params: {
      'p_lat': null, 'p_lng': null, 'p_radius_km': null, 'p_category_id': categoryId,
      'p_brand_id': null, 'p_search': null, 'p_limit': limit, 'p_offset': offset,
    });
    return (rows as List).map((row) => NearbyProduct.fromMap(Map<String, dynamic>.from(row))).toList();
  }

  Future<List<ShopItem>> getShops() async {
    final rows = await _client.rpc('get_public_shop_directory', params: {'p_lat': null, 'p_lng': null});
    return (rows as List).map((row) => ShopItem.fromMap(Map<String, dynamic>.from(row))).toList();
  }
}
