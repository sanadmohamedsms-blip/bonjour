import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_theme.dart';
import '../../../core/providers/auth_provider.dart';

class PlanogramDetailPage extends ConsumerStatefulWidget {
  final String planogramId;
  const PlanogramDetailPage({super.key, required this.planogramId});

  @override
  ConsumerState<PlanogramDetailPage> createState() => _PlanogramDetailPageState();
}

class _PlanogramDetailPageState extends ConsumerState<PlanogramDetailPage> {
  Map<String, dynamic>? _planogram;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final data = await Supabase.instance.client
          .from('planograms')
          .select('*')
          .eq('id', widget.planogramId)
          .single();
      if (mounted) setState(() { _planogram = Map<String, dynamic>.from(data); _loading = false; });
    } catch (e) {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isManager = ref.watch(isManagerProvider).value ?? false;

    if (_loading) return const Scaffold(body: Center(child: CircularProgressIndicator(color: AppColors.accent)));
    if (_planogram == null) return Scaffold(appBar: AppBar(), body: const Center(child: Text('Not found')));

    final isLocked = _planogram!['is_locked'] == true;
    final planData = _planogram!['planogram_data'] as Map<String, dynamic>? ?? {};
    final shelves = planData['shelves'] as List? ?? [];
    final recommendations = planData['recommendations'] as List? ?? [];

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: Text(_planogram!['title'] ?? 'Planogram'),
        backgroundColor: AppColors.primary,
        actions: [
          if (isManager)
            Container(
              margin: const EdgeInsets.only(right: 12),
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
              decoration: BoxDecoration(
                color: isLocked ? AppColors.gold.withOpacity(0.2) : AppColors.success.withOpacity(0.2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(isLocked ? Icons.lock_rounded : Icons.lock_open_rounded,
                    color: isLocked ? AppColors.gold : AppColors.success, size: 14),
                  const SizedBox(width: 4),
                  Text(isLocked ? 'Locked' : 'Unlocked',
                    style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600,
                      color: isLocked ? AppColors.gold : AppColors.success)),
                ],
              ),
            ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Header card
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: isLocked ? AppColors.gold.withOpacity(0.3) : AppColors.border),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        width: 40, height: 40,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: const Icon(Icons.grid_view_rounded, color: AppColors.primary, size: 22),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(_planogram!['title'] ?? '',
                              style: const TextStyle(fontSize: 15,
                                fontWeight: FontWeight.w700)),
                            if (_planogram!['created_at'] != null)
                              Text(
                                'Generated ${DateFormat('dd MMM yyyy').format(DateTime.tryParse(_planogram!['created_at']) ?? DateTime.now())}',
                                style: const TextStyle(fontSize: 11, color: AppColors.textSecondary)),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (planData['total_products'] != null) ...[
                    const SizedBox(height: 12),
                    const Divider(color: AppColors.divider),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        _MetaStat('${planData['total_products']}', 'Products'),
                        _MetaStat('${shelves.length}', 'Shelves'),
                        _MetaStat('v${_planogram!['version'] ?? 1}', 'Version'),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // AI Recommendations
            if (recommendations.isNotEmpty) ...[
              const SizedBox(height: 20),
              const Text('AI Recommendations',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              Container(
                padding: const EdgeInsets.all(14),
                decoration: BoxDecoration(
                  color: AppColors.gold.withOpacity(0.07),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: AppColors.gold.withOpacity(0.2)),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: recommendations.map((r) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.lightbulb_outline, color: AppColors.gold, size: 14),
                        const SizedBox(width: 8),
                        Expanded(child: Text(r.toString(),
                          style: const TextStyle(fontSize: 12,
                            color: AppColors.textPrimary, height: 1.5))),
                      ],
                    ),
                  )).toList(),
                ),
              ),
            ],

            // Shelves visual
            if (shelves.isNotEmpty) ...[
              const SizedBox(height: 20),
              const Text('Shelf Layout',
                style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
              const SizedBox(height: 8),
              ...shelves.map((shelf) => _ShelfCard(shelf: shelf)),
            ],

            // Manager lock/unlock
            if (isManager) ...[
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () async {
                    await Supabase.instance.client
                        .from('planograms')
                        .update({
                          'is_locked': !isLocked,
                          'locked_at': !isLocked ? DateTime.now().toIso8601String() : null,
                        })
                        .eq('id', widget.planogramId);
                    _load();
                  },
                  icon: Icon(isLocked ? Icons.lock_open_rounded : Icons.lock_rounded,
                    size: 18),
                  label: Text(isLocked ? 'Unlock Planogram' : 'Lock Planogram',
                    style: const TextStyle(fontWeight: FontWeight.w600)),
                  style: OutlinedButton.styleFrom(
                    foregroundColor: isLocked ? AppColors.success : AppColors.gold,
                    side: BorderSide(color: isLocked ? AppColors.success : AppColors.gold),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                ),
              ),
            ],

            const SizedBox(height: 32),
          ],
        ),
      ),
    );
  }
}

class _ShelfCard extends StatelessWidget {
  final dynamic shelf;
  const _ShelfCard({required this.shelf});

  static const _levelColors = {
    'top': AppColors.info,
    'eye': AppColors.success,
    'middle': AppColors.primary,
    'bottom': AppColors.textSecondary,
  };

  @override
  Widget build(BuildContext context) {
    final level = shelf['level'] ?? 'middle';
    final levelColor = _levelColors[level] ?? AppColors.primary;
    final slots = shelf['slots'] as List? ?? [];

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Shelf header
            Padding(
              padding: const EdgeInsets.all(12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: levelColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Text('Shelf ${shelf['shelf_number']} · ${level.toUpperCase()}',
                      style: TextStyle(fontSize: 10,
                        fontWeight: FontWeight.w700, color: levelColor)),
                  ),
                  if (shelf['description'] != null) ...[
                    const SizedBox(width: 8),
                    Flexible(child: Text(shelf['description'],
                      style: const TextStyle(fontSize: 11,
                        color: AppColors.textSecondary), overflow: TextOverflow.ellipsis)),
                  ],
                ],
              ),
            ),

            // Shelf visual
            Container(
              margin: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              height: 80,
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: slots.isEmpty
                  ? const Center(
                      child: Text('Empty shelf',
                        style: TextStyle(fontSize: 12, color: AppColors.textHint)))
                  : ListView.builder(
                      scrollDirection: Axis.horizontal,
                      padding: const EdgeInsets.all(8),
                      itemCount: slots.length,
                      itemBuilder: (_, i) {
                        final slot = slots[i];
                        final priority = slot['priority'] ?? 'normal';
                        Color slotColor = AppColors.primary;
                        if (priority == 'expiring_soon') slotColor = AppColors.expiringSoon;
                        else if (priority == 'featured') slotColor = AppColors.gold;

                        return Padding(
                          padding: const EdgeInsets.only(right: 6),
                          child: Container(
                            width: 60 * ((slot['facings'] ?? 1) as num).toDouble(),
                            decoration: BoxDecoration(
                              color: slotColor.withOpacity(0.12),
                              borderRadius: BorderRadius.circular(6),
                              border: Border.all(color: slotColor.withOpacity(0.3)),
                            ),
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(Icons.inventory_2_rounded, color: slotColor, size: 16),
                                const SizedBox(height: 2),
                                Padding(
                                  padding: const EdgeInsets.symmetric(horizontal: 4),
                                  child: Text(slot['product_name'] ?? '',
                                    textAlign: TextAlign.center,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(fontSize: 8,
                                      fontWeight: FontWeight.w600, color: slotColor, height: 1.2)),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
            ),

            // Slot list details
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
              child: Wrap(
                spacing: 6,
                runSpacing: 4,
                children: slots.map<Widget>((slot) {
                  final priority = slot['priority'] ?? 'normal';
                  Color c = AppColors.primary;
                  if (priority == 'expiring_soon') c = AppColors.expiringSoon;
                  else if (priority == 'featured') c = AppColors.gold;
                  return Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 3),
                    decoration: BoxDecoration(
                      color: c.withOpacity(0.08), borderRadius: BorderRadius.circular(4)),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('${slot['position']}.',
                          style: TextStyle(fontSize: 9, color: c)),
                        const SizedBox(width: 3),
                        Text(slot['product_name'] ?? '',
                          style: TextStyle(fontSize: 9,
                            fontWeight: FontWeight.w600, color: c)),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _MetaStat extends StatelessWidget {
  final String value;
  final String label;
  const _MetaStat(this.value, this.label);

  @override
  Widget build(BuildContext context) => Expanded(
    child: Column(
      children: [
        Text(value, style: const TextStyle(fontSize: 18,
          fontWeight: FontWeight.w700, color: AppColors.primary)),
        Text(label, style: const TextStyle(fontSize: 10,
          color: AppColors.textSecondary)),
      ],
    ),
  );
}
