import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';
import 'package:intl/intl.dart';

import '../../../core/constants/app_theme.dart';
import '../../../core/providers/auth_provider.dart';

class AddProductPage extends ConsumerStatefulWidget {
  const AddProductPage({super.key});

  @override
  ConsumerState<AddProductPage> createState() => _AddProductPageState();
}

class _AddProductPageState extends ConsumerState<AddProductPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _barcodeCtrl = TextEditingController();
  final _categoryCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _priceCtrl = TextEditingController();
  final _stockCtrl = TextEditingController(text: '0');

  XFile? _imageFile;
  bool _loading = false;
  String? _selectedLocationId;
  List<Map<String, dynamic>> _locations = [];
  List<DateTime> _expirationDates = [];

  @override
  void initState() {
    super.initState();
    _loadLocations();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _barcodeCtrl.dispose();
    _categoryCtrl.dispose();
    _descCtrl.dispose();
    _priceCtrl.dispose();
    _stockCtrl.dispose();
    super.dispose();
  }

  Future<void> _loadLocations() async {
    final user = await ref.read(currentUserProvider.future);
    if (user == null) return;
    final data = await Supabase.instance.client
        .from('locations')
        .select('id, name, type')
        .eq('branch_id', user['branch_id'])
        .eq('is_active', true)
        .order('name');
    if (mounted) setState(() => _locations = List<Map<String, dynamic>>.from(data));
  }

  Future<void> _pickImage(ImageSource source) async {
    final picker = ImagePicker();
    final file = await picker.pickImage(source: source, maxWidth: 1024, imageQuality: 80);
    if (file != null) setState(() => _imageFile = file);
  }

  Future<String?> _uploadImage(String branchId) async {
    if (_imageFile == null) return null;
    try {
      final userId = Supabase.instance.client.auth.currentUser!.id;
      final ext = _imageFile!.path.split('.').last;
      final path = '$branchId/$userId/${const Uuid().v4()}.$ext';
      final bytes = await File(_imageFile!.path).readAsBytes();
      await Supabase.instance.client.storage
          .from('product-images')
          .uploadBinary(path, bytes,
            fileOptions: FileOptions(contentType: 'image/$ext', upsert: false));
      return Supabase.instance.client.storage
          .from('product-images')
          .getPublicUrl(path);
    } catch (e) {
      debugPrint('Image upload error: $e');
      return null;
    }
  }

  Future<void> _addExpiryDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime.now().add(const Duration(days: 30)),
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 3650)),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.accent,
            onPrimary: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (date != null) setState(() => _expirationDates.add(date));
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _loading = true);

    try {
      final user = await ref.read(currentUserProvider.future);
      if (user == null) throw Exception('Not authenticated');
      final branchId = user['branch_id'];

      // Upload image
      final imageUrl = await _uploadImage(branchId);

      // Insert product
      final productData = await Supabase.instance.client
          .from('products')
          .insert({
            'branch_id': branchId,
            'location_id': _selectedLocationId,
            'name': _nameCtrl.text.trim(),
            'barcode': _barcodeCtrl.text.trim().isEmpty ? null : _barcodeCtrl.text.trim(),
            'category': _categoryCtrl.text.trim().isEmpty ? null : _categoryCtrl.text.trim(),
            'description': _descCtrl.text.trim().isEmpty ? null : _descCtrl.text.trim(),
            'image_url': imageUrl,
            'unit_price': _priceCtrl.text.trim().isEmpty ? null : double.tryParse(_priceCtrl.text),
            'stock_quantity': int.tryParse(_stockCtrl.text) ?? 0,
            'created_by': user['id'],
            'updated_by': user['id'],
          })
          .select()
          .single();

      // Insert expiration dates
      if (_expirationDates.isNotEmpty) {
        await Supabase.instance.client.from('expiration_dates').insert(
          _expirationDates.map((d) => {
            'product_id': productData['id'],
            'expiration_date': d.toIso8601String().split('T')[0],
            'quantity': 1,
            'added_by': user['id'],
          }).toList(),
        );
      }

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
          content: Text('Product added successfully!',
            style: TextStyle()),
          backgroundColor: AppColors.success,
          behavior: SnackBarBehavior.floating,
        ));
        context.go('/products/${productData['id']}');
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('Error: $e', style: const TextStyle()),
          backgroundColor: AppColors.error,
          behavior: SnackBarBehavior.floating,
        ));
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.surface,
      appBar: AppBar(
        title: const Text('Add Product'),
        backgroundColor: AppColors.primary,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
          onPressed: () => context.pop(),
        ),
        actions: [
          TextButton(
            onPressed: _loading ? null : _save,
            child: _loading
                ? const SizedBox(width: 20, height: 20,
                    child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                : const Text('Save',
                    style: TextStyle(color: Colors.white,
                      fontWeight: FontWeight.w600, fontSize: 14)),
          ),
        ],
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [

              // ── Image Picker ──
              Center(
                child: GestureDetector(
                  onTap: () => _showImagePicker(),
                  child: Container(
                    width: 120, height: 120,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: AppColors.border, width: 2),
                    ),
                    child: _imageFile != null
                        ? ClipRRect(
                            borderRadius: BorderRadius.circular(14),
                            child: Image.file(File(_imageFile!.path), fit: BoxFit.cover))
                        : Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.add_a_photo_outlined,
                                color: AppColors.textHint, size: 32),
                              const SizedBox(height: 6),
                              const Text('Add Photo',
                                style: TextStyle(fontSize: 11,
                                  color: AppColors.textHint)),
                            ],
                          ),
                  ),
                ),
              ),
              const SizedBox(height: 24),

              // ── Basic Info ──
              _SectionLabel('Basic Information'),
              const SizedBox(height: 12),

              _FormField(
                controller: _nameCtrl,
                label: 'Product Name *',
                icon: Icons.label_outline,
                validator: (v) => (v == null || v.isEmpty) ? 'Required' : null,
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(child: _FormField(
                    controller: _barcodeCtrl,
                    label: 'Barcode',
                    icon: Icons.qr_code_rounded,
                    keyboardType: TextInputType.number,
                  )),
                  const SizedBox(width: 12),
                  Expanded(child: _FormField(
                    controller: _categoryCtrl,
                    label: 'Category',
                    icon: Icons.category_outlined,
                  )),
                ],
              ),
              const SizedBox(height: 12),

              _FormField(
                controller: _descCtrl,
                label: 'Description',
                icon: Icons.notes_rounded,
                maxLines: 3,
              ),
              const SizedBox(height: 12),

              Row(
                children: [
                  Expanded(child: _FormField(
                    controller: _priceCtrl,
                    label: 'Unit Price',
                    icon: Icons.attach_money_rounded,
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                  )),
                  const SizedBox(width: 12),
                  Expanded(child: _FormField(
                    controller: _stockCtrl,
                    label: 'Stock Qty',
                    icon: Icons.inventory_rounded,
                    keyboardType: TextInputType.number,
                  )),
                ],
              ),

              const SizedBox(height: 24),

              // ── Location ──
              _SectionLabel('Location'),
              const SizedBox(height: 12),

              DropdownButtonFormField<String>(
                value: _selectedLocationId,
                hint: const Text('Select location',
                  style: TextStyle(fontSize: 13, color: AppColors.textHint)),
                decoration: InputDecoration(
                  prefixIcon: const Icon(Icons.location_on_outlined, size: 20),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border)),
                  enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.border)),
                  focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
                    borderSide: const BorderSide(color: AppColors.primary, width: 2)),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                ),
                items: _locations.map((loc) => DropdownMenuItem<String>(
                  value: loc['id'],
                  child: Text('${loc['name']} (${loc['type']})',
                    style: const TextStyle(fontSize: 13)),
                )).toList(),
                onChanged: (v) => setState(() => _selectedLocationId = v),
                style: const TextStyle(fontSize: 13,
                  color: AppColors.textPrimary),
              ),

              const SizedBox(height: 24),

              // ── Expiration Dates ──
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  _SectionLabel('Expiration Dates'),
                  TextButton.icon(
                    onPressed: _addExpiryDate,
                    icon: const Icon(Icons.add_rounded, size: 16),
                    label: const Text('Add Date',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
                    style: TextButton.styleFrom(foregroundColor: AppColors.accent),
                  ),
                ],
              ),
              const SizedBox(height: 8),

              if (_expirationDates.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: const Text('No expiration dates added.\nTap "Add Date" to add one.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 12,
                      color: AppColors.textHint, height: 1.5)),
                )
              else
                ...(_expirationDates.asMap().entries.map((entry) {
                  final i = entry.key;
                  final date = entry.value;
                  return Padding(
                    padding: const EdgeInsets.only(bottom: 8),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: AppColors.border),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.calendar_today_rounded,
                            size: 16, color: AppColors.accent),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(DateFormat('dd MMMM yyyy').format(date),
                              style: const TextStyle(fontSize: 13,
                                color: AppColors.textPrimary, fontWeight: FontWeight.w500)),
                          ),
                          IconButton(
                            icon: const Icon(Icons.close, size: 16, color: AppColors.error),
                            onPressed: () =>
                                setState(() => _expirationDates.removeAt(i)),
                            padding: EdgeInsets.zero,
                            constraints: const BoxConstraints(),
                          ),
                        ],
                      ),
                    ),
                  );
                })),

              const SizedBox(height: 32),

              SizedBox(
                width: double.infinity,
                height: 52,
                child: ElevatedButton(
                  onPressed: _loading ? null : _save,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.accent,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                  ),
                  child: _loading
                      ? const SizedBox(width: 22, height: 22,
                          child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                      : const Text('Save Product',
                          style: TextStyle(fontSize: 15,
                            fontWeight: FontWeight.w600, color: Colors.white)),
                ),
              ),
              const SizedBox(height: 32),
            ],
          ),
        ),
      ),
    );
  }

  void _showImagePicker() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (_) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(height: 8),
            Container(width: 40, height: 4,
              decoration: BoxDecoration(color: AppColors.border,
                borderRadius: BorderRadius.circular(2))),
            const SizedBox(height: 16),
            const Text('Select Image Source',
              style: TextStyle(fontSize: 16,
                fontWeight: FontWeight.w700, color: AppColors.textPrimary)),
            const SizedBox(height: 16),
            ListTile(
              leading: const Icon(Icons.camera_alt_rounded, color: AppColors.primary),
              title: const Text('Camera',
                style: TextStyle(fontWeight: FontWeight.w500)),
              onTap: () { Navigator.pop(context); _pickImage(ImageSource.camera); },
            ),
            ListTile(
              leading: const Icon(Icons.photo_library_rounded, color: AppColors.primary),
              title: const Text('Photo Library',
                style: TextStyle(fontWeight: FontWeight.w500)),
              onTap: () { Navigator.pop(context); _pickImage(ImageSource.gallery); },
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }
}

class _SectionLabel extends StatelessWidget {
  final String text;
  const _SectionLabel(this.text);

  @override
  Widget build(BuildContext context) => Text(text,
    style: const TextStyle(fontSize: 13,
      fontWeight: FontWeight.w700, color: AppColors.textSecondary,
      letterSpacing: 0.4));
}

class _FormField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final IconData icon;
  final int maxLines;
  final TextInputType? keyboardType;
  final String? Function(String?)? validator;

  const _FormField({
    required this.controller,
    required this.label,
    required this.icon,
    this.maxLines = 1,
    this.keyboardType,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      maxLines: maxLines,
      keyboardType: keyboardType,
      validator: validator,
      style: const TextStyle(fontSize: 13, color: AppColors.textPrimary),
      decoration: InputDecoration(
        labelText: label,
        prefixIcon: Icon(icon, size: 18, color: AppColors.textSecondary),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border)),
        enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.border)),
        focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.primary, width: 2)),
        errorBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: AppColors.error)),
        filled: true,
        fillColor: Colors.white,
        labelStyle: const TextStyle(fontSize: 12,
          color: AppColors.textSecondary),
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        errorStyle: const TextStyle(fontSize: 11, color: AppColors.error),
      ),
    );
  }
}
