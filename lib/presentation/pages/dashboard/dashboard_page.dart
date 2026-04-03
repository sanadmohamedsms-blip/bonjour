import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_theme.dart';
import '../../../core/providers/auth_provider.dart';

// ── Providers ──────────────────────────────────────────────
final dashboardStatsProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final user = await ref.watch(currentUserProvider.future);
  if (user == null) return {};
  final branchId = user['branch_id'];
  if (branchId == null) return {};

  final result = await Supabase.instance.client
      .rpc('get_dashboard_stats', params: {'p_branch_id': branchId});
  return Map<String, dynamic>.from(result as Map);
});

final expiringSoonProvider = FutureProvider<List<Map<String, dynamic>>>((ref) async {
  final user = await ref.watch(currentUserProvider.future);
  if (user == null) return [];
  final branchId = user['branch_id'];
  if (branchId == null) return [];

  final today = DateTime.now().toIso8601String().split('T')[0];
  final future = DateTime.now().add(const Duration(days: 14)).toIso8601String().split('T')[0];

  final data = await Supabase.instance.client
      .from('expiration_dates')
      .select('id, expiration_date, quantity, products!inner(id, name, image_url, category, branch_id)')
      .gte('expiration_date', today)
      .lte('expiration_date', future)
      .eq('products.branch_id', branchId)
      .order('expiration_date')
      .limit(20);

  return List<Map<String, dynamic>>.from(data);
});

// ── Page ───────────────────────────────────────────────────
class DashboardPage extends ConsumerWidget {
  const DashboardPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final userAsync = ref.watch(currentUserProvider);
    final statsAsync = ref.watch(dashboardStatsProvider);
    final expiringAsync = ref.watch(expiringSoonProvider);
    final isManagerAsync = ref.watch(isManagerProvider);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: RefreshIndicator(
        color: AppColors.accent,
        onRefresh: () async {
          ref.invalidate(dashboardStatsProvider);
          ref.invalidate(expiringSoonProvider);
        },
        child: CustomScrollView(
          slivers: [
            // ── App Bar ──
            SliverAppBar(
              expandedHeight: 140,
              pinned: true,
              backgroundColor: AppColors.primary,
              flexibleSpace: FlexibleSpaceBar(
                background: Container(
                  decoration: const BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppColors.primary, Color(0xFF1A3050)],
                    ),
                  ),
                  padding: const EdgeInsets.fromLTRB(20, 56, 20, 16),
                  child: userAsync.when(
                    data: (user) => Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        Row(
                          children: [
                            _Avatar(name: user?['full_name'] ?? 'User'),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text('Hello, ${(user?['full_name'] ?? 'User').split(' ').first}!',
                                    style: const TextStyle(fontSize: 18,
                                      fontWeight: FontWeight.w700, color: Colors.white)),
                                  Row(
                                    children: [
                                      Container(
                                        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                        decoration: BoxDecoration(
                                          color: (user?['role'] == 'manager' ? AppColors.gold : AppColors.success)
                                              .withOpacity(0.2),
                                          borderRadius: BorderRadius.circular(6),
                                        ),
                                        child: Text(
                                          (user?['role'] ?? 'employee').toUpperCase(),
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w600,
                                            color: user?['role'] == 'manager' ? AppColors.gold : AppColors.success,
                                            letterSpacing: 0.8,
                                          ),
                                        ),
                                      ),
                                      if (user?['branches'] != null) ...[
                                        const SizedBox(width: 6),
                                        Flexible(
                                          child: Text(user!['branches']['name'] ?? '',
                                            style: const TextStyle(fontSize: 11, color: Color(0xFF7A9AAA)),
                                            overflow: TextOverflow.ellipsis),
                                        ),
                                      ],
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.notifications_none_rounded,
                                color: Colors.white, size: 24),
                              onPressed: () {},
                            ),
                          ],
                        ),
                      ],
                    ),
                    loading: () => const SizedBox.shrink(),
                    error: (_, __) => const SizedBox.shrink(),
                  ),
                ),
              ),
            ),

            // ── Stats Cards ──
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
                child: statsAsync.when(
                  data: (stats) => Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const _SectionHeader('Inventory Overview'),
                      const SizedBox(height: 12),
                      GridView.count(
                        crossAxisCount: 2,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        childAspectRatio: 1.5,
                        children: [
                          _StatCard(
                            label: 'Total Products',
                            value: '${stats['total_products'] ?? 0}',
                            icon: Icons.inventory_2_rounded,
                            color: AppColors.primary,
                            onTap: () => context.go('/products'),
                          ),
                          _StatCard(
                            label: 'Expiring Soon',
                            value: '${stats['expiring_soon'] ?? 0}',
                            icon: Icons.timer_rounded,
                            color: AppColors.expiringSoon,
                            urgent: (stats['expiring_soon'] ?? 0) > 0,
                            onTap: () => context.go('/products'),
                          ),
                          _StatCard(
                            label: 'Expired',
                            value: '${stats['expired'] ?? 0}',
                            icon: Icons.warning_rounded,
                            color: AppColors.error,
                            urgent: (stats['expired'] ?? 0) > 0,
                            onTap: () => context.go('/products'),
                          ),
                          _StatCard(
                            label: 'No Expiry Date',
                            value: '${stats['no_expiration'] ?? 0}',
                            icon: Icons.help_outline_rounded,
                            color: AppColors.info,
                            onTap: () => context.go('/products'),
                          ),
                        ],
                      ),
                    ],
                  ),
                  loading: () => const _StatsShimmer(),
                  error: (e, _) => _ErrorCard(message: e.toString()),
                ),
              ),
            ),

            // ── Quick Actions (Manager only) ──
            isManagerAsync.when(
              data: (isManager) => isManager
                  ? SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.fromLTRB(16, 24, 16, 0),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const _SectionHeader('Quick Actions'),
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Expanded(child: _QuickAction(
                                  icon: Icons.auto_awesome_rounded,
                                  label: 'Generate\nPlanogram',
                                  color: AppColors.gold,
                                  onTap: () => context.go('/planograms'),
                                )),
                                const SizedBox(width: 10),
                                Expanded(child: _QuickAction(
                                  icon: Icons.person_add_rounded,
                                  label: 'Add\nEmployee',
                                  color: AppColors.success,
                                  onTap: () => context.go('/employees'),
                                )),
                                const SizedBox(width: 10),
                                Expanded(child: _QuickAction(
                                  icon: Icons.add_location_rounded,
                                  label: 'Add\nLocation',
                                  color: AppColors.info,
                                  onTap: () => context.go('/locations'),
                                )),
                              ],
                            ),
                          ],
                        ),
                      ),
                    )
                  : const SliverToBoxAdapter(child: SizedBox.shrink()),
              loading: () => const SliverToBoxAdapter(child: SizedBox.shrink()),
              error: (_, __) => const SliverToBoxAdapter(child: SizedBox.shrink()),
            ),

            // ── Expiring Soon List ──
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 24, 16, 8),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const _SectionHeader('Expiring Within 14 Days'),
                    TextButton(
                      onPressed: () => context.go('/products'),
                      child: const Text('See All',
                        style: TextStyle(fontSize: 12,
                          color: AppColors.accent, fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
            ),

            expiringAsync.when(
              data: (items) => items.isEmpty
                  ? SliverToBoxAdapter(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        child: _EmptyState(
                          icon: Icons.check_circle_outline_rounded,
                          message: 'No products expiring soon',
                          color: AppColors.success,
                        ),
                      ),
                    )
                  : SliverList(
                      delegate: SliverChildBuilderDelegate(
                        (context, index) {
                          final item = items[index];
                          final product = item['products'] as Map<String, dynamic>;
                          final expDate = DateTime.tryParse(item['expiration_date'] ?? '');
                          final daysLeft = expDate != null
                              ? expDate.difference(DateTime.now()).inDays
                              : null;

                          return _ExpiryListItem(
                            productName: product['name'] ?? 'Unknown',
                            category: product['category'],
                            imageUrl: product['image_url'],
                            expirationDate: item['expiration_date'],
                            daysLeft: daysLeft,
                            quantity: item['quantity'],
                            onTap: () => context.go('/products/${product['id']}'),
                          );
                        },
                        childCount: items.length,
                      ),
                    ),
              loading: () => const SliverToBoxAdapter(
                child: Center(
                  child: Padding(
                    padding: EdgeInsets.all(32),
                    child: CircularProgressIndicator(color: AppColors.accent),
                  ),
                ),
              ),
              error: (e, _) => SliverToBoxAdapter(
                child: _ErrorCard(message: e.toString()),
              ),
            ),

            const SliverToBoxAdapter(child: SizedBox(height: 100)),
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => context.go('/products/add'),
        backgroundColor: AppColors.accent,
        icon: const Icon(Icons.add_rounded, color: Colors.white),
        label: const Text('Add Product',
          style: TextStyle(fontWeight: FontWeight.w600,
            color: Colors.white, fontSize: 13)),
      ),
    );
  }
}

// ── Widgets ────────────────────────────────────────────────

class _Avatar extends StatelessWidget {
  final String name;
  const _Avatar({required this.name});

  @override
  Widget build(BuildContext context) {
    final initials = name.trim().split(' ')
        .where((s) => s.isNotEmpty)
        .take(2)
        .map((s) => s[0].toUpperCase())
        .join();
    return CircleAvatar(
      radius: 22,
      backgroundColor: AppColors.accent.withOpacity(0.3),
      child: Text(initials,
        style: const TextStyle(fontWeight: FontWeight.w700,
          fontSize: 14, color: Colors.white)),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final String title;
  const _SectionHeader(this.title);

  @override
  Widget build(BuildContext context) {
    return Text(title,
      style: const TextStyle(fontSize: 15,
        fontWeight: FontWeight.w700, color: AppColors.textPrimary));
  }
}

class _StatCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color color;
  final bool urgent;
  final VoidCallback? onTap;

  const _StatCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.color,
    this.urgent = false,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: urgent ? color.withOpacity(0.3) : AppColors.border,
            width: urgent ? 1.5 : 1,
          ),
          boxShadow: urgent
              ? [BoxShadow(color: color.withOpacity(0.12), blurRadius: 12, offset: const Offset(0, 4))]
              : [],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: color.withOpacity(0.1),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(icon, color: color, size: 20),
            ),
            Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(value,
                  style: TextStyle(fontSize: 24,
                    fontWeight: FontWeight.w700, color: color)),
                Text(label,
                  style: const TextStyle(fontSize: 11,
                    color: AppColors.textSecondary, fontWeight: FontWeight.w500),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _QuickAction extends StatelessWidget {
  final IconData icon;
  final String label;
  final Color color;
  final VoidCallback onTap;

  const _QuickAction({
    required this.icon,
    required this.label,
    required this.color,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: color.withOpacity(0.15)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 6),
            Text(label,
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 11,
                fontWeight: FontWeight.w600, color: color, height: 1.3)),
          ],
        ),
      ),
    );
  }
}

class _ExpiryListItem extends StatelessWidget {
  final String productName;
  final String? category;
  final String? imageUrl;
  final String? expirationDate;
  final int? daysLeft;
  final int? quantity;
  final VoidCallback? onTap;

  const _ExpiryListItem({
    required this.productName,
    this.category,
    this.imageUrl,
    this.expirationDate,
    this.daysLeft,
    this.quantity,
    this.onTap,
  });

  Color get _statusColor {
    if (daysLeft == null) return AppColors.textHint;
    if (daysLeft! <= 0) return AppColors.error;
    if (daysLeft! <= 3) return AppColors.error;
    if (daysLeft! <= 7) return AppColors.expiringSoon;
    return AppColors.warning;
  }

  String get _daysText {
    if (daysLeft == null) return 'Unknown';
    if (daysLeft! <= 0) return 'Expired';
    if (daysLeft! == 1) return '1 day left';
    return '$daysLeft days left';
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
      child: GestureDetector(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _statusColor.withOpacity(0.2)),
          ),
          child: Row(
            children: [
              // Product image / placeholder
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: imageUrl != null
                    ? Image.network(imageUrl!, width: 48, height: 48, fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => _PlaceholderImg())
                    : _PlaceholderImg(),
              ),
              const SizedBox(width: 12),

              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(productName,
                      style: const TextStyle(fontSize: 13,
                        fontWeight: FontWeight.w600, color: AppColors.textPrimary),
                      maxLines: 1, overflow: TextOverflow.ellipsis),
                    if (category != null)
                      Text(category!,
                        style: const TextStyle(fontSize: 11,
                          color: AppColors.textSecondary)),
                    if (expirationDate != null)
                      Text(
                        DateFormat('dd MMM yyyy').format(
                          DateTime.tryParse(expirationDate!) ?? DateTime.now()),
                        style: TextStyle(fontSize: 11,
                          color: _statusColor, fontWeight: FontWeight.w500),
                      ),
                  ],
                ),
              ),

              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _statusColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text(_daysText,
                      style: TextStyle(fontSize: 10,
                        fontWeight: FontWeight.w700, color: _statusColor)),
                  ),
                  if (quantity != null) ...[
                    const SizedBox(height: 4),
                    Text('Qty: $quantity',
                      style: const TextStyle(fontSize: 11,
                        color: AppColors.textHint)),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _PlaceholderImg extends StatelessWidget {
  @override
  Widget build(BuildContext context) => Container(
    width: 48, height: 48,
    color: AppColors.surfaceAlt,
    child: const Icon(Icons.image_not_supported_outlined,
      color: AppColors.textHint, size: 20),
  );
}

class _StatsShimmer extends StatelessWidget {
  const _StatsShimmer();

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(height: 18, width: 140, decoration: BoxDecoration(
          color: AppColors.surfaceAlt, borderRadius: BorderRadius.circular(6))),
        const SizedBox(height: 12),
        GridView.count(
          crossAxisCount: 2, shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 12, crossAxisSpacing: 12, childAspectRatio: 1.5,
          children: List.generate(4, (_) => Container(
            decoration: BoxDecoration(color: AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(16)))),
        ),
      ],
    );
  }
}

class _ErrorCard extends StatelessWidget {
  final String message;
  const _ErrorCard({required this.message});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.all(16),
      child: Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: AppColors.error.withOpacity(0.08),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: AppColors.error.withOpacity(0.2)),
        ),
        child: Row(
          children: [
            const Icon(Icons.error_outline, color: AppColors.error, size: 20),
            const SizedBox(width: 8),
            Expanded(child: Text(message,
              style: const TextStyle(fontSize: 12, color: AppColors.error))),
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  final IconData icon;
  final String message;
  final Color color;

  const _EmptyState({required this.icon, required this.message, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: color.withOpacity(0.06),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: color.withOpacity(0.15)),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color, size: 22),
          const SizedBox(width: 10),
          Text(message,
            style: TextStyle(fontSize: 13,
              fontWeight: FontWeight.w500, color: color)),
        ],
      ),
    );
  }
}
