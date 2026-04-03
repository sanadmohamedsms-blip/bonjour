import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_theme.dart';
import '../../../core/providers/auth_provider.dart';

class LocationsPage extends ConsumerStatefulWidget {
  const LocationsPage({super.key});

  @override
  ConsumerState<LocationsPage> createState() => _LocationsPageState();
}

class _LocationsPageState extends ConsumerState<LocationsPage> {
  List<Map<String, dynamic>> _tree = [];
  bool _loading = true;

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
        .from('locations')
        .select('*')
        .eq('branch_id', user['branch_id'])
        .eq('is_active', true)
        .order('position_order');

    final list = List<Map<String, dynamic>>.from(data);
    final map = <String, Map<String, dynamic>>{};
    final roots = <Map<String, dynamic>>[];

    for (final loc in list) {
      map[loc['id']] = {...loc, 'children': <Map<String, dynamic>>[]};
    }
    for (final loc in list) {
      final parentId = loc['parent_id'];
      if (parentId != null && map.containsKey(parentId)) {
        (map[parentId]!['children'] as List).add(map[loc['id']]!);
      } else {
        roots.add(map[loc['id']]!);
      }
    }

    if (mounted) setState(() { _tree = roots; _loading = false; });
  }

  void _showAddDialog({Map<String, dynamic>? parent}) {
    final nameCtrl = TextEditingController();
    String selectedType = parent == null ? 'island' :
        parent['type'] == 'island' ? 'gondola' :
        parent['type'] == 'gondola' ? 'shelf' : 'shelf';

    final validTypes = parent == null
        ? ['island']
        : parent['type'] == 'island' ? ['gondola']
        : parent['type'] == 'gondola' ? ['shelf', 'fridge']
        : ['shelf', 'fridge'];

    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(
          parent == null ? 'Add Island' : 'Add to ${parent['name']}',
          style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              autofocus: true,
              decoration: InputDecoration(
                labelText: 'Location Name',
                border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
              ),
              style: const TextStyle(fontSize: 14),
            ),
            if (validTypes.length > 1) ...[
              const SizedBox(height: 12),
              StatefulBuilder(
                builder: (ctx, setSt) => DropdownButtonFormField<String>(
                  value: selectedType,
                  decoration: InputDecoration(
                    labelText: 'Type',
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  ),
                  items: validTypes.map((t) => DropdownMenuItem(
                    value: t, child: Text(t.toUpperCase(),
                      style: const TextStyle(fontSize: 13)))).toList(),
                  onChanged: (v) { if (v != null) setSt(() => selectedType = v); },
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel', style: TextStyle())),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              Navigator.pop(context);
              final user = await ref.read(currentUserProvider.future);
              await Supabase.instance.client.from('locations').insert({
                'branch_id': user!['branch_id'],
                'name': nameCtrl.text.trim(),
                'type': selectedType,
                'parent_id': parent?['id'],
              });
              _load();
            },
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.accent,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8))),
            child: const Text('Add', style: TextStyle(color: Colors.white))),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isManager = ref.watch(isManagerProvider).value ?? false;

    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Locations'),
        backgroundColor: AppColors.primary,
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator(color: AppColors.accent))
          : _tree.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.location_off_rounded, size: 56, color: AppColors.textHint),
                      const SizedBox(height: 12),
                      const Text('No locations configured',
                        style: TextStyle(fontSize: 15,
                          color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
                      if (isManager) ...[
                        const SizedBox(height: 20),
                        ElevatedButton.icon(
                          onPressed: () => _showAddDialog(),
                          icon: const Icon(Icons.add_rounded),
                          label: const Text('Add Island',
                            style: TextStyle(fontWeight: FontWeight.w600)),
                          style: ElevatedButton.styleFrom(backgroundColor: AppColors.accent,
                            foregroundColor: Colors.white,
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
                        ),
                      ],
                    ],
                  ),
                )
              : RefreshIndicator(
                  color: AppColors.accent,
                  onRefresh: _load,
                  child: ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: _tree.length,
                    itemBuilder: (_, i) => _LocationNode(
                      node: _tree[i],
                      depth: 0,
                      isManager: isManager,
                      onAdd: (node) => _showAddDialog(parent: node),
                      onDelete: (id) async {
                        await Supabase.instance.client
                            .from('locations').update({'is_active': false}).eq('id', id);
                        _load();
                      },
                    ),
                  ),
                ),
      floatingActionButton: isManager
          ? FloatingActionButton(
              onPressed: () => _showAddDialog(),
              backgroundColor: AppColors.accent,
              child: const Icon(Icons.add_location_alt_rounded, color: Colors.white),
            )
          : null,
    );
  }
}

class _LocationNode extends StatefulWidget {
  final Map<String, dynamic> node;
  final int depth;
  final bool isManager;
  final void Function(Map<String, dynamic>?) onAdd;
  final Function(String) onDelete;

  const _LocationNode({
    required this.node,
    required this.depth,
    required this.isManager,
    required this.onAdd,
    required this.onDelete,
  });

  @override
  State<_LocationNode> createState() => _LocationNodeState();
}

class _LocationNodeState extends State<_LocationNode> {
  bool _expanded = true;

  static const _typeColors = {
    'island': AppColors.primary,
    'gondola': AppColors.info,
    'shelf': AppColors.success,
    'fridge': Color(0xFF00BCD4),
  };

  static const _typeIcons = {
    'island': Icons.store_mall_directory_rounded,
    'gondola': Icons.view_week_rounded,
    'shelf': Icons.shelves,
    'fridge': Icons.kitchen_rounded,
  };

  @override
  Widget build(BuildContext context) {
    final type = widget.node['type'] ?? 'shelf';
    final color = _typeColors[type] ?? AppColors.primary;
    final icon = _typeIcons[type] ?? Icons.location_on;
    final children = (widget.node['children'] as List?) ?? [];
    final canAddChild = type == 'island' || type == 'gondola';

    return Padding(
      padding: EdgeInsets.only(left: widget.depth * 16.0, right: 0, top: 0, bottom: 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 3),
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: color.withValues(alpha: 0.15)),
              ),
              child: ListTile(
                dense: true,
                contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 2),
                leading: Container(
                  width: 32, height: 32,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(icon, color: color, size: 18),
                ),
                title: Text(widget.node['name'] ?? '',
                  style: const TextStyle(fontSize: 13,
                    fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                subtitle: Text(type.toUpperCase(),
                  style: TextStyle(fontSize: 10,
                    fontWeight: FontWeight.w600, color: color, letterSpacing: 0.5)),
                trailing: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (widget.isManager && canAddChild)
                      IconButton(
                        icon: Icon(Icons.add_circle_outline, color: color, size: 18),
                        onPressed: () => widget.onAdd(widget.node),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                      ),
                    if (widget.isManager)
                      IconButton(
                        icon: const Icon(Icons.delete_outline, color: AppColors.error, size: 18),
                        onPressed: () => widget.onDelete(widget.node['id']),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                      ),
                    if (children.isNotEmpty)
                      IconButton(
                        icon: Icon(_expanded ? Icons.expand_less : Icons.expand_more,
                          color: AppColors.textHint, size: 20),
                        onPressed: () => setState(() => _expanded = !_expanded),
                        padding: EdgeInsets.zero,
                        constraints: const BoxConstraints(minWidth: 28, minHeight: 28),
                      ),
                  ],
                ),
              ),
            ),
          ),
          if (_expanded && children.isNotEmpty)
            ...children.map((child) => _LocationNode(
              node: child,
              depth: widget.depth + 1,
              isManager: widget.isManager,
              onAdd: widget.onAdd,
              onDelete: widget.onDelete,
            )),
        ],
      ),
    );
  }
}
