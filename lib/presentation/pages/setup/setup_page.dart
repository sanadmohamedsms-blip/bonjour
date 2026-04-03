import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../../core/constants/app_theme.dart';
import '../../../core/services/config_service.dart';
import '../../../main.dart';

class SetupPage extends ConsumerStatefulWidget {
  const SetupPage({super.key});

  @override
  ConsumerState<SetupPage> createState() => _SetupPageState();
}

class _SetupPageState extends ConsumerState<SetupPage> {
  final _formKey = GlobalKey<FormState>();
  final _supabaseUrlCtrl = TextEditingController();
  final _supabaseAnonKeyCtrl = TextEditingController();
  final _openAiKeyCtrl = TextEditingController();
  final _backendUrlCtrl = TextEditingController(text: 'http://localhost:3000/api/v1');

  bool _loading = false;
  bool _showAnonKey = false;
  bool _showOpenAiKey = false;
  String? _error;

  @override
  void dispose() {
    _supabaseUrlCtrl.dispose();
    _supabaseAnonKeyCtrl.dispose();
    _openAiKeyCtrl.dispose();
    _backendUrlCtrl.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() { _loading = true; _error = null; });

    try {
      // Test connection
      await Supabase.initialize(
        url: _supabaseUrlCtrl.text.trim(),
        anonKey: _supabaseAnonKeyCtrl.text.trim(),
      );

      // Verify connection works
      await Supabase.instance.client.from('profiles').select('id').limit(1);

      final configService = ref.read(configServiceProvider);
      await configService.saveConfig(
        supabaseUrl: _supabaseUrlCtrl.text.trim(),
        supabaseAnonKey: _supabaseAnonKeyCtrl.text.trim(),
        openAiKey: _openAiKeyCtrl.text.trim().isEmpty ? null : _openAiKeyCtrl.text.trim(),
        backendUrl: _backendUrlCtrl.text.trim().isEmpty ? null : _backendUrlCtrl.text.trim(),
      );

      if (mounted) context.go('/auth/login');
    } catch (e) {
      setState(() {
        _error = 'Connection failed. Please check your Supabase URL and Anon Key.\n\n${e.toString()}';
      });
    } finally {
      if (mounted) setState(() { _loading = false; });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.primary,
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(24),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 24),
              // Logo
              Row(
                children: [
                  Container(
                    width: 48,
                    height: 48,
                    decoration: BoxDecoration(
                      color: AppColors.accent,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: const Icon(Icons.store_rounded, color: Colors.white, size: 28),
                  ),
                  const SizedBox(width: 12),
                  const Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('Bonjour Team',
                        style: TextStyle(fontSize: 20,
                          fontWeight: FontWeight.w700, color: Colors.white)),
                      Text('Initial Setup',
                        style: TextStyle(fontSize: 12,
                          color: Color(0xFF9AA5BC), letterSpacing: 1)),
                    ],
                  ),
                ],
              ),

              const SizedBox(height: 40),
              const Text('Connect Your Backend',
                style: TextStyle(fontSize: 24,
                  fontWeight: FontWeight.w700, color: Colors.white)),
              const SizedBox(height: 8),
              const Text('Enter your Supabase and API credentials to get started.',
                style: TextStyle(fontSize: 14, color: Color(0xFF9AA5BC))),

              const SizedBox(height: 32),

              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.primaryLight,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.white.withOpacity(0.08)),
                ),
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _SectionTitle('Supabase', Icons.cloud_outlined),
                      const SizedBox(height: 16),

                      _SetupField(
                        controller: _supabaseUrlCtrl,
                        label: 'Supabase URL',
                        hint: 'https://xxxx.supabase.co',
                        icon: Icons.link_rounded,
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Required';
                          if (!v.startsWith('https://')) return 'Must start with https://';
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      _SetupField(
                        controller: _supabaseAnonKeyCtrl,
                        label: 'Supabase Anon Key',
                        hint: 'eyJhbGc...',
                        icon: Icons.key_rounded,
                        obscureText: !_showAnonKey,
                        suffixIcon: IconButton(
                          icon: Icon(_showAnonKey ? Icons.visibility_off : Icons.visibility,
                            color: AppColors.textHint, size: 20),
                          onPressed: () => setState(() => _showAnonKey = !_showAnonKey),
                        ),
                        validator: (v) {
                          if (v == null || v.isEmpty) return 'Required';
                          if (v.length < 20) return 'Invalid key';
                          return null;
                        },
                      ),

                      const SizedBox(height: 24),
                      _SectionTitle('OpenAI (Optional)', Icons.auto_awesome_outlined),
                      const SizedBox(height: 16),

                      _SetupField(
                        controller: _openAiKeyCtrl,
                        label: 'OpenAI API Key',
                        hint: 'sk-...',
                        icon: Icons.psychology_outlined,
                        obscureText: !_showOpenAiKey,
                        suffixIcon: IconButton(
                          icon: Icon(_showOpenAiKey ? Icons.visibility_off : Icons.visibility,
                            color: AppColors.textHint, size: 20),
                          onPressed: () => setState(() => _showOpenAiKey = !_showOpenAiKey),
                        ),
                      ),

                      const SizedBox(height: 24),
                      _SectionTitle('Backend API (Optional)', Icons.dns_outlined),
                      const SizedBox(height: 16),

                      _SetupField(
                        controller: _backendUrlCtrl,
                        label: 'Backend Base URL',
                        hint: 'https://api.yourapp.com/api/v1',
                        icon: Icons.api_rounded,
                      ),

                      if (_error != null) ...[
                        const SizedBox(height: 16),
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.error.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: AppColors.error.withOpacity(0.3)),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.error_outline, color: AppColors.error, size: 16),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(_error!,
                                  style: const TextStyle(fontSize: 12, color: AppColors.error)),
                              ),
                            ],
                          ),
                        ),
                      ],

                      const SizedBox(height: 24),

                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          onPressed: _loading ? null : _save,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: AppColors.accent,
                            padding: const EdgeInsets.symmetric(vertical: 16),
                            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                          ),
                          child: _loading
                              ? const SizedBox(height: 20, width: 20,
                                  child: CircularProgressIndicator(color: Colors.white, strokeWidth: 2))
                              : const Text('Save & Connect',
                                  style: TextStyle(fontSize: 15,
                                    fontWeight: FontWeight.w600, color: Colors.white)),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(height: 24),
            ],
          ),
        ),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final IconData icon;
  const _SectionTitle(this.title, this.icon);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: AppColors.gold, size: 18),
        const SizedBox(width: 8),
        Text(title,
          style: const TextStyle(fontSize: 13,
            fontWeight: FontWeight.w600, color: AppColors.gold, letterSpacing: 0.5)),
      ],
    );
  }
}

class _SetupField extends StatelessWidget {
  final TextEditingController controller;
  final String label;
  final String hint;
  final IconData icon;
  final bool obscureText;
  final Widget? suffixIcon;
  final String? Function(String?)? validator;

  const _SetupField({
    required this.controller,
    required this.label,
    required this.hint,
    required this.icon,
    this.obscureText = false,
    this.suffixIcon,
    this.validator,
  });

  @override
  Widget build(BuildContext context) {
    return TextFormField(
      controller: controller,
      obscureText: obscureText,
      validator: validator,
      style: const TextStyle(fontSize: 13, color: Colors.white),
      decoration: InputDecoration(
        labelText: label,
        hintText: hint,
        prefixIcon: Icon(icon, color: AppColors.textHint, size: 18),
        suffixIcon: suffixIcon,
        filled: true,
        fillColor: Colors.white.withOpacity(0.06),
        labelStyle: const TextStyle(fontSize: 12, color: AppColors.textHint),
        hintStyle: const TextStyle(fontSize: 12, color: Color(0xFF4A5A72)),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.12)),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.12)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.gold, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.error),
        ),
        errorStyle: const TextStyle(fontSize: 11, color: AppColors.error),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      ),
    );
  }
}
