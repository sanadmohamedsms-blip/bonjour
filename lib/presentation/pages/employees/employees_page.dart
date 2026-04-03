import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_theme.dart';
import '../../../core/providers/auth_provider.dart';

class EmployeesPage extends ConsumerStatefulWidget {
  const EmployeesPage({super.key});

  @override
  ConsumerState<EmployeesPage> createState() => _EmployeesPageState();
}

class _EmployeesPageState extends ConsumerState<EmployeesPage> {
  List<Map<String, dynamic>> _employees = [];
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
        .from('profiles')
        .select('id, full_name, email, role, is_active, created_at')
        .eq('branch_id', user['branch_id'])
        .eq('role', 'employee')
        .order('full_name');

    if (mounted) setState(() {
      _employees = List<Map<String, dynamic>>.from(data);
      _loading = false;
    });
  }

  void _showCreateDialog() {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    bool obscure = true;
    bool creating = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSt) => Padding(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(ctx).viewInsets.bottom + 24,
            left: 24, right: 24, top: 24,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 40, height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.success.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10)),
                    child: const Icon(Icons.person_add_rounded, color: AppColors.success, size: 22)),
                  const SizedBox(width: 12),
                  const Text('Add Employee',
                    style: TextStyle(fontSize: 18,
                      fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
                ],
              ),
              const SizedBox(height: 6),
              const Text('Employee will be able to log in immediately after creation.',
                style: TextStyle(fontSize: 12, color: AppColors.textSecondary)),
              const SizedBox(height: 20),

              _SheetField(controller: nameCtrl, label: 'Full Name *', icon: Icons.person_outline),
              const SizedBox(height: 12),
              _SheetField(controller: emailCtrl, label: 'Email *',
                icon: Icons.email_outlined, keyboardType: TextInputType.emailAddress),
              const SizedBox(height: 12),
              TextFormField(
                controller: passCtrl,
                obscureText: obscure,
                style: const TextStyle(fontSize: 14),
                decoration: InputDecoration(
                  labelText: 'Password * (min 8 chars)',
                  prefixIcon: const Icon(Icons.lock_outline, size: 18),
                  suffixIcon: IconButton(
                    icon: Icon(obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined, size: 18),
                    onPressed: () => setSt(() => obscure = !obscure)),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                ),
              ),
              const SizedBox(height: 20),

              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: creating ? null : () async {
                    if (nameCtrl.text.trim().isEmpty ||
                        emailCtrl.text.trim().isEmpty ||
                        passCtrl.text.length < 8) {
                      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
                        content: Text('Please fill all fields (password min 8 chars)',
                          style: TextStyle()),
                        backgroundColor: AppColors.error));
                      return;
                    }

                    setSt(() => creating = true);
                    try {
                      final user = await ref.read(currentUserProvider.future);

                      // Call backend endpoint (create-employee)
                      // In production: use ApiClient.instance.post('/users/create-employee', ...)
                      // For demo with Supabase admin SDK (handled by backend):
                      // The backend creates the auth user + profile
                      // Here we show the pattern calling via Supabase functions or backend
                      final response = await Supabase.instance.client.functions.invoke(
                        'create-employee',
                        body: {
                          'full_name': nameCtrl.text.trim(),
                          'email': emailCtrl.text.trim(),
                          'password': passCtrl.text,
                          'branch_id': user?['branch_id'],
                        },
                      );

                      if (response.status != 200) throw Exception(response.data.toString());

                      if (ctx.mounted) Navigator.pop(ctx);
                      _load();
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text('${nameCtrl.text.trim()} added successfully!',
                            style: const TextStyle()),
                          backgroundColor: AppColors.success,
                          behavior: SnackBarBehavior.floating,
                        ));
                      }
                    } catch (e) {
                      setSt(() => creating = false);
                      if (mounted) {
                        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
                          content: Text('Error: $e', style: const TextStyle()),
                          backgroundColor: AppColors.error));
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.success,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  child: creating
                      ? const SizedBox(width: 20, height: 20,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Text('Create Employee Account',
                          style: TextStyle(fontWeight: FontWeight.w600,
                            fontSize: 14, color: Colors.white)),
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(title: const Text('Team Members'), backgroundColor: AppColors.primary),
      body: RefreshIndicator(
        color: AppColors.accent,
        onRefresh: _load,
        child: _loading
            ? const Center(child: CircularProgressIndicator(color: AppColors.accent))
            : _employees.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        const Icon(Icons.people_outline_rounded, size: 56, color: AppColors.textHint),
                        const SizedBox(height: 12),
                        const Text('No employees yet',
                          style: TextStyle(fontSize: 15,
                            color: AppColors.textSecondary, fontWeight: FontWeight.w500)),
                        const SizedBox(height: 6),
                        const Text('Create employee accounts for your team',
                          style: TextStyle(fontSize: 12, color: AppColors.textHint)),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    itemCount: _employees.length,
                    itemBuilder: (_, i) {
                      final emp = _employees[i];
                      final isActive = emp['is_active'] == true;
                      final initials = (emp['full_name'] ?? 'U')
                          .split(' ').where((s) => s.isNotEmpty).take(2)
                          .map((s) => s[0].toUpperCase()).join();

                      return Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
                        child: Container(
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: isActive ? AppColors.border : AppColors.error.withOpacity(0.2)),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                radius: 22,
                                backgroundColor: isActive
                                    ? AppColors.primary.withOpacity(0.12)
                                    : AppColors.error.withOpacity(0.08),
                                child: Text(initials,
                                  style: TextStyle(fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                    color: isActive ? AppColors.primary : AppColors.error)),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(emp['full_name'] ?? '',
                                      style: const TextStyle(fontSize: 14,
                                        fontWeight: FontWeight.w600, color: AppColors.textPrimary)),
                                    Text(emp['email'] ?? '',
                                      style: const TextStyle(fontSize: 11,
                                        color: AppColors.textSecondary)),
                                    Row(
                                      children: [
                                        Container(
                                          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
                                          decoration: BoxDecoration(
                                            color: isActive
                                                ? AppColors.success.withOpacity(0.1)
                                                : AppColors.error.withOpacity(0.1),
                                            borderRadius: BorderRadius.circular(4),
                                          ),
                                          child: Text(isActive ? 'Active' : 'Inactive',
                                            style: TextStyle(fontSize: 9,
                                              fontWeight: FontWeight.w700,
                                              color: isActive ? AppColors.success : AppColors.error)),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuButton<String>(
                                icon: const Icon(Icons.more_vert, color: AppColors.textHint, size: 20),
                                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                                itemBuilder: (_) => [
                                  PopupMenuItem(
                                    value: 'toggle',
                                    child: Row(
                                      children: [
                                        Icon(isActive ? Icons.block_rounded : Icons.check_circle_outline,
                                          size: 16,
                                          color: isActive ? AppColors.warning : AppColors.success),
                                        const SizedBox(width: 8),
                                        Text(isActive ? 'Deactivate' : 'Activate',
                                          style: const TextStyle(fontSize: 13)),
                                      ],
                                    ),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Row(
                                      children: [
                                        const Icon(Icons.delete_outline, size: 16, color: AppColors.error),
                                        const SizedBox(width: 8),
                                        Text('Remove', style: TextStyle(fontSize: 13, color: AppColors.error)),
                                      ],
                                    ),
                                  ),
                                ],
                                onSelected: (action) async {
                                  if (action == 'toggle') {
                                    await Supabase.instance.client
                                        .from('profiles')
                                        .update({'is_active': !isActive})
                                        .eq('id', emp['id']);
                                    _load();
                                  } else if (action == 'delete') {
                                    final confirm = await showDialog<bool>(
                                      context: context,
                                      builder: (_) => AlertDialog(
                                        title: const Text('Remove Employee',
                                          style: TextStyle(fontWeight: FontWeight.w700)),
                                        content: Text(
                                          'Remove ${emp['full_name']} from the team? This cannot be undone.',
                                          style: const TextStyle()),
                                        actions: [
                                          TextButton(onPressed: () => Navigator.pop(context, false),
                                            child: const Text('Cancel')),
                                          TextButton(onPressed: () => Navigator.pop(context, true),
                                            child: const Text('Remove',
                                              style: TextStyle(color: AppColors.error))),
                                        ],
                                      ),
                                    );
                                    if (confirm == true) {
                                      await Supabase.instance.client.functions.invoke(
                                        'delete-employee', body: {'user_id': emp['id']});
                                      _load();
                                    }
                                  }
                                },
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showCreateDialog,
        backgroundColor: AppColors.success,
        icon: const Icon(Icons.person_add_rounded, color: Colors.white),
        label: const Text('Add Employee',
          style: TextStyle(fontWeight: FontWeight.w600,
            color: Colors.white, fontSize: 13)),
      ),
    );
  }
}

class _SheetField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final TextInputType? keyboardType;

  const _SheetField({required this.controller, required this.label, required this.icon, this.keyboardType});

  @override
  Widget build(BuildContext context) => TextField(
    controller: controller,
    keyboardType: keyboardType,
    style: const TextStyle(fontSize: 14),
    decoration: InputDecoration(
      labelText: label,
      prefixIcon: Icon(icon, size: 18),
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
      contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    ),
  );
}
