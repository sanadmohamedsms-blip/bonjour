// product_detail_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';
import '../../../core/constants/app_theme.dart';
import '../../../core/providers/auth_provider.dart';

class ProductDetailPage extends ConsumerStatefulWidget {
  final String productId;
  const ProductDetailPage({super.key, required this.productId});

  @override
  ConsumerState<ProductDetailPage> createState() => _ProductDetailPageState();
}

class _ProductDetailPageState extends ConsumerState<ProductDetailPage> {
  Map<String, dynamic>? _product;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await Supabase.instance.client
          .from('products')
          .select('*, locations(id, name, type), expiration_dates(id, expiration_date, quantity, batch_number)')
          .eq('id', widget.productId)
          .single();
      if (mounted) setState(() { _product = Map<String, dynamic>.from(data); _loading = false; });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _addExpiry() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 30)),
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(colorScheme: const ColorScheme.light(
          primary: AppColors.accent, onPrimary: Colors.white)),
        child: child!,
      ),
    );
    if (date == null) return;
    final user = await ref.read(currentUserProvider.future);
    await Supabase.instance.client.from('expiration_dates').insert({
      'product_id': widget.productId,
      'expiration_date': date.toIso8601String().split('T')[0],
      'quantity': 1,
      'added_by': user?['id'],
    });
    _load();
  }

  @override
  Widget build(BuildContext context) {
    final isManagerAsync = ref.watch(isManagerProvider);
    final isManager = isManagerAsync.value ?? false;

    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator(color: AppColors.accent)));
    if (_product == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('Product not found')));

    final expirations = (_product!['expiration_dates'] as List?) ?? [];
    expirations.sort((a, b) =>
        (a['expiration_date'] ?? '').compareTo(b['expiration_date'] ?? ''));

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: _product!['image_url'] != null ? 260 : 120,
            pinned: true,
            backgroundColor: AppColors.primary,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_rounded),
              onPressed: () => context.pop(),
            ),
            actions: [
              if (isManager)
                IconButton(
                  icon: const Icon(Icons.delete_outline_rounded, color: Colors.white70),
                  onPressed: () async {
                    final confirm = await showDialog<bool>(
                      context: context,
                      builder: (_) => AlertDialog(
                        title: const Text('Delete Product',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                        content: const Text('Are you sure you want to delete this product?',
                          style: TextStyle()),
                        actions: [
                          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
                          TextButton(onPressed: () => Navigator.pop(context, true),
                            child: const Text('Delete', style: TextStyle(color: AppColors.error))),
                        ],
                      ),
                    );
                    if (confirm == true) {
                      await Supabase.instance.client
                          .from('products').update({'is_active': false}).eq('id', widget.productId);
                      if (mounted) context.go('/products');
                    }
                  },
                ),
            ],
            flexibleSpace: FlexibleSpaceBar(
              background: _product!['image_url'] != null
                  ? Image.network(_product!['image_url'], fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Container(color: AppColors.primary))
                  : Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(colors: [AppColors.primary, Color(0xFF1A3050)],
                          begin: Alignment.topLeft, end: Alignment.bottomRight)),
                      child: const Center(child: Icon(Icons.inventory_2_rounded,
                        color: Colors.white30, size: 80))),
            ),
          ),

          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // Name + category
                  Text(_product!['name'] ?? '',
                    style: const TextStyle(fontSize: 22,
                      fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      if (_product!['category'] != null)
                        _InfoChip(_product!['category'], AppColors.info),
                      if (_product!['locations'] != null) ...[
                        const SizedBox(width: 8),
                        _InfoChip(_product!['locations']['name'], AppColors.primary),
                      ],
                    ],
                  ),

                  const SizedBox(height: 20),

                  // Details
                  _DetailRow(Icons.attach_money_rounded, 'Unit Price',
                    _product!['unit_price'] != null ? '${_product!['unit_price']}' : 'N/A'),
                  _DetailRow(Icons.inventory_rounded, 'Stock', '${_product!['stock_quantity'] ?? 0}'),
                  if (_product!['barcode'] != null)
                    _DetailRow(Icons.qr_code_rounded, 'Barcode', _product!['barcode']),
                  if (_product!['description'] != null && _product!['description'].toString().isNotEmpty)
                    _DetailRow(Icons.notes_rounded, 'Description', _product!['description']),

                  const SizedBox(height: 24),

                  // Expiration dates section
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Expiration Dates',
                        style: TextStyle(fontSize: 16,
                          fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                      TextButton.icon(
                        onPressed: _addExpiry,
                        icon: const Icon(Icons.add_rounded, size: 16),
                        label: const Text('Add',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                        style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),

                  if (expirations.isEmpty)
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceAlt,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: const Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.calendar_today_outlined, color: AppColors.textHint, size: 18),
                          SizedBox(width: 8),
                          Text('No expiration dates',
                            style: TextStyle(fontSize: 13,
                              color: AppColors.textHint)),
                        ],
                      ),
                    )
                  else
                    ...expirations.map((exp) {
                      final date = DateTime.tryParse(exp['expiration_date'] ?? '');
                      final daysLeft = date != null ? date.difference(DateTime.now()).inDays : null;
                      Color color = AppColors.success;
                      if (daysLeft != null) {
                        if (daysLeft < 0) color = AppColors.error;
                        else if (daysLeft <= 7) color = AppColors.error;
                        else if (daysLeft <= 14) color = AppColors.expiringSoon;
                      }
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: color.withOpacity(0.2)),
                          ),
                          child: Row(
                            children: [
                              Container(
                                width: 8, height: 8,
                                decoration: BoxDecoration(color: color, shape: BoxShape.circle),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      date != null
                                          ? DateFormat('dd MMMM yyyy').format(date)
                                          : exp['expiration_date'],
                                      style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600)),
                                    if (exp['batch_number'] != null)
                                      Text('Batch: ${exp['batch_number']}',
                                        style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                                  ],
                                ),
                              ),
                              Container(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                                decoration: BoxDecoration(
                                  color: color.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Text(
                                  daysLeft == null ? '?' :
                                  daysLeft < 0 ? 'Expired' :
                                  daysLeft == 0 ? 'Today' :
                                  '$daysLeft days',
                                  style: TextStyle(fontSize: 10,
                                    fontWeight: FontWeight.w700, color: color),
                                ),
                              ),
                              if (isManager) ...[
                                const SizedBox(width: 8),
                                GestureDetector(
                                  onTap: () async {
                                    await Supabase.instance.client
                                        .from('expiration_dates').delete().eq('id', exp['id']);
                                    _load();
                                  },
                                  child: const Icon(Icons.close, size: 16, color: AppColors.error),
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    }),

                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InfoChip extends StatelessWidget {
  final String label;
  final Color color;
  const _InfoChip(this.label, this.color);

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
    decoration: BoxDecoration(
      color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(8)),
    child: Text(label,
      style: TextStyle(fontSize: 11,
        fontWeight: FontWeight.w600, color: color)),
  );
}

class _DetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _DetailRow(this.icon, this.label, this.value);

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 6),
    child: Row(
      children: [
        Icon(icon, size: 16, color: AppColors.textSecondary),
        const SizedBox(width: 8),
        Text('$label: ', style: const TextStyle(fontSize: 13, color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
        Expanded(child: Text(value, style: const TextStyle(fontSize: 13, color: AppColors.textPrimary, fontWeight: FontWeight.w600),
          overflow: TextOverflow.ellipsis)),
      ],
    ),
  );
}
