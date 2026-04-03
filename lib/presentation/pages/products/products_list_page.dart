import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_theme.dart';
import '../../../core/providers/auth_provider.dart';

// ── Providers ──────────────────────────────────────────────
final productsFilterProvider = StateProvider<_ProductFilter>((ref) => const _ProductFilter());

class _ProductFilter {
  final String search;
  final String? locationId;
  final String? category;
  final String sortBy; // 'name' | 'expiry' | 'category'

  const _ProductFilter({
    this.search = '',
    this.locationId,
    this.category,
    this.sortBy = 'expiry',
  });

  _ProductFilter copyWith({String? search, String? locationId, String? category, String? sortBy}) =>
      _ProductFilter(
        search: search ?? this.search,
        locationId: locationId,
        category: category,
        sortBy: sortBy ?? this.sortBy,
      );
}

final productsListProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final user = await ref.watch(currentUserProvider.future);
  if (user == null) return [];
  final branchId = user['branch_id'];
  final filter = ref.watch(productsFilterProvider);

  var query = Supabase.instance.client
      .from('products')
      .select('*, locations(id, name, type), expiration_dates(id, expiration_date, quantity)')
      .eq('branch_id', branchId)
      .eq('is_active', true);

  if (filter.locationId != null) query = query.eq('location_id', filter.locationId!);
  if (filter.category != null && filter.category!.isNotEmpty) {
    query = query.eq('category', filter.category!);
  }
  if (filter.search.isNotEmpty) query = query.ilike('name', '%${filter.search}%');

  final data = await query.order('name');
  final list = List<Map<String, dynamic>>.from(data);

  // Sort by nearest expiry client-side
  if (filter.sortBy == 'expiry') {
    list.sort((a, b) {
      final ae = _nearestExpiry(a);
      final be = _nearestExpiry(b);
      if (ae == null && be == null) return 0;
      if (ae == null) return 1;
      if (be == null) return -1;
      return ae.compareTo(be);
    });
  }

  return list;
});

DateTime? _nearestExpiry(Map<String, dynamic> p) {
  final dates = p['expiration_dates'] as List?;
  if (dates == null || dates.isEmpty) return null;
  return dates
      .map((e) => DateTime.tryParse(e['expiration_date'] ?? ''))
      .whereType<DateTime>()
      .fold<DateTime?>(null, (min, d) => min == null || d.isBefore(min) ? d : min);
}

// ── Page ───────────────────────────────────────────────────
class ProductsListPage extends ConsumerStatefulWidget {
  const ProductsListPage({super.key});

  @override
  ConsumerState<ProductsListPage> createState() => _ProductsListPageState();
}

class _ProductsListPageState extends ConsumerState<ProductsListPage> {
  final _searchCtrl = TextEditingController();

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final productsAsync = ref.watch(productsListProvider);
    final filter = ref.watch(productsFilterProvider);
    final isManagerAsync = ref.watch(isManagerProvider);
    final isManager = isManagerAsync.value ?? false;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Products'),
        backgroundColor: AppColors.primary,
        actions: [
          if (isManager)
            IconButton(
              icon: const Icon(Icons.add_circle_outline_rounded),
              onPressed: () => context.go('/products/add'),
            ),
        ],
      ),
      body: Column(
        children: [
          // Search + filter bar
          Container(
            color: AppColors.primary,
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: Column(
              children: [
                // Search
                TextField(
                  controller: _searchCtrl,
                  onChanged: (v) => ref.read(productsFilterProvider.notifier)
                      .state = filter.copyWith(search: v),
                  style: const TextStyle(fontSize: 13, color: Colors.white),
                  decoration: InputDecoration(
                    hintText: 'Search products...',
                    hintStyle: TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 13),
                    prefixIcon: Icon(Icons.search_rounded, color: Colors.white.withOpacity(0.5), size: 20),
                    suffixIcon: filter.search.isNotEmpty
                        ? IconButton(
                            icon: Icon(Icons.clear, color: Colors.white.withOpacity(0.5), size: 18),
                            onPressed: () {
                              _searchCtrl.clear();
                              ref.read(productsFilterProvider.notifier).state =
                                  filter.copyWith(search: '');
                            },
                          )
                        : null,
                    filled: true,
                    fillColor: Colors.white.withOpacity(0.1),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                  ),
                ),
                const SizedBox(height: 10),
                // Sort chips
                SizedBox(
                  height: 32,
                  child: ListView(
                    scrollDirection: Axis.horizontal,
                    children: [
                      _SortChip(label: 'By Expiry', value: 'expiry', current: filter.sortBy,
                        onTap: () => ref.read(productsFilterProvider.notifier).state = filter.copyWith(sortBy: 'expiry')),
                      const SizedBox(width: 8),
                      _SortChip(label: 'By Name', value: 'name', current: filter.sortBy,
                        onTap: () => ref.read(productsFilterProvider.notifier).state = filter.copyWith(sortBy: 'name')),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // List
          Expanded(
            child: RefreshIndicator(
              color: AppColors.accent,
              onRefresh: () async => ref.invalidate(productsListProvider),
              child: productsAsync.when(
                data: (products) => products.isEmpty
                    ? const Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.inventory_2_outlined, size: 56, color: AppColors.textHint),
                            SizedBox(height: 12),
                            Text('No products found',
                              style: TextStyle(fontSize: 15,
                                color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
                          ],
                        ),
                      )
                    : ListView.builder(
                        itemCount: products.length,
                        padding: const EdgeInsets.symmetric(vertical: 8),
                        itemBuilder: (context, i) => _ProductTile(
                          product: products[i],
                          onTap: () => context.go('/products/${products[i]['id']}'),
                        ),
                      ),
                loading: () => const Center(child: CircularProgressIndicator(color: AppColors.accent)),
                error: (e, _) => Center(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Text('Error: $e',
                      textAlign: TextAlign.center,
                      style: const TextStyle(color: AppColors.error)),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: () => context.go('/products/add'),
        backgroundColor: AppColors.accent,
        child: const Icon(Icons.add_rounded, color: Colors.white),
      ),
    );
  }
}

class _SortChip extends StatelessWidget {
  final String label;
  final String value;
  final String current;
  final VoidCallback onTap;

  const _SortChip({
    required this.label, required this.value,
    required this.current, required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final selected = value == current;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: selected ? AppColors.accent : Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: selected ? AppColors.accent : Colors.white.withOpacity(0.2),
          ),
        ),
        child: Text(label,
          style: TextStyle(fontSize: 11,
            fontWeight: FontWeight.w600,
            color: selected ? Colors.white : Colors.white.withOpacity(0.7))),
      ),
    );
  }
}

class _ProductTile extends StatelessWidget {
  final Map<String, dynamic> product;
  final VoidCallback onTap;

  const _ProductTile({required this.product, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final expirations = (product['expiration_dates'] as List?) ?? [];
    final nearest = expirations.isNotEmpty
        ? expirations
            .map((e) => DateTime.tryParse(e['expiration_date'] ?? ''))
            .whereType<DateTime>()
            .fold<DateTime?>(null, (m, d) => m == null || d.isBefore(m) ? d : m)
        : null;

    final daysLeft = nearest != null
        ? nearest.difference(DateTime.now()).inDays
        : null;

    Color statusColor = AppColors.textHint;
    String statusText = 'No expiry';
    if (daysLeft != null) {
      if (daysLeft < 0) { statusColor = AppColors.error; statusText = 'EXPIRED'; }
      else if (daysLeft <= 3) { statusColor = AppColors.error; statusText = '$daysLeft days'; }
      else if (daysLeft <= 7) { statusColor = AppColors.expiringSoon; statusText = '$daysLeft days'; }
      else if (daysLeft <= 14) { statusColor = AppColors.warning; statusText = '$daysLeft days'; }
      else { statusColor = AppColors.success; statusText = '$daysLeft days'; }
    }

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              // Image
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: product['image_url'] != null
                    ? Image.network(product['image_url'], width: 54, height: 54,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _PlaceholderImage())
                    : _PlaceholderImage(),
              ),
              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(product['name'] ?? '',
                      style: const TextStyle(fontSize: 14,
                        fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                    const SizedBox(height: 2),
                    Row(
                      children: [
                        if (product['category'] != null)
                          _Tag(product['category'], AppColors.info.withOpacity(0.1), AppColors.info),
                        if (product['locations'] != null) ...[
                          const SizedBox(width: 6),
                          _Tag(product['locations']['name'],
                            AppColors.primary.withOpacity(0.08), AppColors.primary),
                        ],
                      ],
                    ),
                    if (nearest != null) ...[
                      const SizedBox(height: 4),
                      Text(DateFormat('dd MMM yyyy').format(nearest),
                        style: const TextStyle(fontSize: 11,
                          color: AppColors.textSecondary)),
                    ],
                  ],
                ),
              ),

              // Status badge
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(statusText,
                      style: TextStyle(fontSize: 10,
                        fontWeight: FontWeight.w700, color: statusColor)),
                  ),
                  if (expirations.isNotEmpty) ...[
                    const SizedBox(height: 4),
                    Text('${expirations.length} batch${expirations.length > 1 ? 'es' : ''}',
                      style: const TextStyle(fontSize: 10,
                        color: AppColors.textHint)),
                  ],
                ],
              ),

              const SizedBox(width: 4),
              const Icon(Icons.chevron_right_rounded, color: AppColors.textHint, size: 18),
            ],
          ),
        ),
      ),
    );
  }
}

class _Tag extends StatelessWidget {
  final String text;
  final Color bg;
  final Color fg;

  const _Tag(this.text, this.bg, this.fg);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
    decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(4)),
    child: Text(text,
      style: TextStyle(fontSize: 10, color: fg, fontWeight: FontWeight.w500),
      maxLines: 1, overflow: TextOverflow.ellipsis),
  );
}

class _PlaceholderImage extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    width: 54, height: 54, color: AppColors.surfaceAlt,
    child: const Icon(Icons.inventory_2_outlined, color: AppColors.textHint, size: 24),
  );
}
