import 'package:flutter/material.dart';
import '../../data/models/marketplace_models.dart';
import '../theme/app_theme.dart';

class ProductCard extends StatelessWidget {
  const ProductCard({super.key, required this.product});
  final HomeProduct product;

  @override
  Widget build(BuildContext context) => Container(
    width: 158, padding: const EdgeInsets.all(10),
    decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(18), border: Border.all(color: const Color(0xFFE9EEEA))),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      ClipRRect(
        borderRadius: BorderRadius.circular(13),
        child: SizedBox(height: 112, width: double.infinity,
          child: product.imageUrl == null || product.imageUrl!.isEmpty
            ? const ColoredBox(color: Color(0xFFF2F5F2), child: Icon(Icons.phone_android_rounded, size: 42, color: AppTheme.muted))
            : Image.network(product.imageUrl!, fit: BoxFit.contain, errorBuilder: (_, __, ___) => const ColoredBox(color: Color(0xFFF2F5F2), child: Icon(Icons.phone_android_rounded, size: 42, color: AppTheme.muted))),
        ),
      ),
      const SizedBox(height: 9),
      Text(product.name, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: AppTheme.ink)),
      if (product.brand != null && product.brand!.isNotEmpty) ...[
        const SizedBox(height: 3),
        Text(product.brand!, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: AppTheme.muted)),
      ],
      const Spacer(),
      Text(product.minPriceUsd == null ? 'اعرف السعر من المتاجر' : '\u0024${product.minPriceUsd!.toStringAsFixed(0)}', style: const TextStyle(color: AppTheme.green, fontWeight: FontWeight.w800)),
      Text('${product.offersCount} متجر', style: const TextStyle(fontSize: 11, color: AppTheme.muted)),
    ]),
  );
}
