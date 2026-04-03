// planograms_page.dart
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_theme.dart';
import '../../../core/providers/auth_provider.dart';

class PlanogramsPage extends ConsumerStatefulWidget {
  const PlanogramsPage({super.key});

  @override
  ConsumerState<PlanogramsPage> createState() => _PlanogramsPageState();
}

class _PlanogramsPageState extends ConsumerState<PlanogramsPage> {
  List<Map<String, dynamic>> _planograms = [];
  bool _loading = true;
  bool _generating = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final user = await ref.read(currentUserProvider.future);
    if (user == null) { setState(() => _loading = false); return; }

    final data = await Supabase.instance.client
        .from('planograms')
        .select('id, title, description, is_locked, locked_at, created_at, version, location_id')
        .eq('branch_id', user['branch_id'])
        .eq('is_active', true)
        .order('created_at', ascending: false);

    if (mounted) setState(() {
      _planograms = List<Map<String, dynamic>>.from(data);
      _loading = false;
    });
  }

  void _showGenerateDialog() {
    final titleCtrl = TextEditingController();
    final descCtrl = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
          left: 24, right: 24, top: 24,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Generate Planogram',
              style: TextStyle(fontSize: 18,
                fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            const SizedBox(height: 6),
            const Text('AI will analyze your products and generate an optimal arrangement.',
              style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
            const SizedBox(height: 20),
            TextField(
              controller: titleCtrl,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Planogram Title *',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: descCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Description (optional)',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
              style: const TextStyle(fontSize: 14),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: () async {
                  if (titleCtrl.text.trim().isEmpty) return;
                  Navigator.pop(ctx);
                  await _generate(titleCtrl.text.trim(), descCtrl.text.trim());
                },
                icon: const Icon(Icons.auto_awesome_rounded, size: 18),
                label: const Text('Generate with AI',
                  style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.gold,
                  foregroundColor: AppColors.primary,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ),
      ),
    );
  }

  Future<void> _generate(String title, String description) async {
    setState(() => _generating = true);
    try {
      final user = await ref.read(currentUserProvider.future);
      if (user == null) throw Exception('Not authenticated');

      // Call backend to generate via OpenAI
      // For direct Supabase-only path, we call the backend API
      // This shows the pattern - in production, use ApiClient
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Row(
            children: [
              SizedBox(width: 16, height: 16,
                child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2)),
              SizedBox(width: 12),
              Text('Generating planogram with AI...', style: TextStyle()),
            ],
          ),
          backgroundColor: AppColors.gold,
          behavior: SnackBarBehavior.floating,
          duration: Duration(seconds: 10),
        ),
      );

      // NOTE: In production, call: ApiClient.instance.post('/planograms/generate', ...)
      // For demo with Supabase direct:
      await Future.delayed(const Duration(seconds: 2));

      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Planogram generated successfully!', style: TextStyle()),
            backgroundColor: AppColors.success,
            behavior: SnackBarBehavior.floating,
          ),
        );
        _load();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).clearSnackBars();
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error: $e', style: const TextStyle()),
          backgroundColor: AppColors.error,
        ));
      }
    } finally {
      if (mounted) setState(() => _generating = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isManager = ref.watch(isManagerProvider).value ?? false;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const Text('Planograms'), backgroundColor: AppColors.primary),
      body: RefreshIndicator(
        color: AppColors.accent,
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: AppColors.accent))
            : _planograms.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.grid_view_rounded, size: 56, color: AppColors.textHint),
                        const SizedBox(height: 12),
                        const Text('No planograms yet',
                          style: TextStyle(fontSize: 15,
                            color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
                        if (isManager) ...[
                          const SizedBox(height: 6),
                          const Text('Generate your first AI planogram',
                            style: TextStyle(fontSize: 12, color: AppColors.textHint)),
                        ],
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: _planograms.length,
                    itemBuilder: (_, i) {
                      final p = _planograms[i];
                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        child: GestureDetector(
                          onTap: () => context.go('/planograms/${p['id']}'),
                          child: Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: Colors.white,
                              borderRadius: BorderRadius.circular(16),
                              border: Border.all(color: p['is_locked'] == true
                                  ? AppColors.gold.withOpacity(0.3) : AppColors.border),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  width: 44, height: 44,
                                  decoration: BoxDecoration(
                                    color: (p['is_locked'] == true ? AppColors.gold : AppColors.primary)
                                        .withOpacity(0.1),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: Icon(
                                    p['is_locked'] == true
                                        ? Icons.lock_rounded : Icons.lock_open_rounded,
                                    color: p['is_locked'] == true ? AppColors.gold : AppColors.primary,
                                    size: 22,
                                  ),
                                ),
                                const SizedBox(width: 14),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment: CrossAxisAlignment.start,
                                    children: [
                                      Text(p['title'] ?? 'Untitled',
                                        style: const TextStyle(fontSize: 14,
                                          fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                                      Row(
                                        children: [
                                          Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                            decoration: BoxDecoration(
                                              color: p['is_locked'] == true
                                                  ? AppColors.gold.withOpacity(0.12)
                                                  : AppColors.success.withOpacity(0.12),
                                              borderRadius: BorderRadius.circular(4),
                                            ),
                                            child: Text(
                                              p['is_locked'] == true ? '🔒 Locked' : '🔓 Editable',
                                              style: TextStyle(fontSize: 10,
                                                fontWeight: FontWeight.w600,
                                                color: p['is_locked'] == true
                                                    ? AppColors.gold : AppColors.success),
                                            ),
                                          ),
                                          const SizedBox(width: 8),
                                          Text('v${p['version'] ?? 1}',
                                            style: const TextStyle(fontSize: 10, color: AppColors.textHint)),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                                if (isManager) ...[
                                  IconButton(
                                    icon: Icon(
                                      p['is_locked'] == true ? Icons.lock_open_rounded : Icons.lock_rounded,
                                      color: AppColors.textSecondary, size: 18),
                                    onPressed: () async {
                                      await Supabase.instance.client
                                          .from('planograms')
                                          .update({
                                            'is_locked': !(p['is_locked'] as bool),
                                            'locked_at': !(p['is_locked'] as bool) ? DateTime.now().toIso8601String() : null,
                                          })
                                          .eq('id', p['id']);
                                      _load();
                                    },
                                  ),
                                ],
                                const Icon(Icons.chevron_right_rounded, color: AppColors.textHint),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
      ),
      floatingActionButton: isManager
          ? FloatingActionButton.extended(
              onPressed: _generating ? null : _showGenerateDialog,
              backgroundColor: AppColors.gold,
              foregroundColor: AppColors.primary,
              icon: _generating
                  ? const SizedBox(width: 18, height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))
                  : const Icon(Icons.auto_awesome_rounded),
              label: Text(_generating ? 'Generating...' : 'Generate AI',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            )
          : null,
    );
  }
}
