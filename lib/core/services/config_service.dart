import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class ConfigService {
  static const _storage = FlutterSecureStorage(
    aOptions: AndroidOptions(encryptedSharedPreferences: true),
    iOptions: IOSOptions(accessibility: KeychainAccessibility.first_unlock),
  );

  static const _keySupabaseUrl = 'supabase_url';
  static const _keySupabaseAnonKey = 'supabase_anon_key';
  static const _keyOpenAiKey = 'openai_api_key';
  static const _keyBackendUrl = 'backend_base_url';

  String? _supabaseUrl;
  String? _supabaseAnonKey;
  String? _openAiKey;
  String? _backendUrl;

  String? get supabaseUrl => _supabaseUrl;
  String? get supabaseAnonKey => _supabaseAnonKey;
  String? get openAiKey => _openAiKey;
  String? get backendUrl => _backendUrl;

  bool get hasValidConfig =>
      _supabaseUrl != null &&
      _supabaseUrl!.startsWith('https://') &&
      _supabaseAnonKey != null &&
      _supabaseAnonKey!.length > 20;

  Future<void> init() async {
    try {
      _supabaseUrl = await _storage.read(key: _keySupabaseUrl);
      _supabaseAnonKey = await _storage.read(key: _keySupabaseAnonKey);
      _openAiKey = await _storage.read(key: _keyOpenAiKey);
      _backendUrl = await _storage.read(key: _keyBackendUrl);
    } catch (e) {
      debugPrint('ConfigService init error: $e');
    }
  }

  Future<void> saveConfig({
    required String supabaseUrl,
    required String supabaseAnonKey,
    String? openAiKey,
    String? backendUrl,
  }) async {
    await _storage.write(key: _keySupabaseUrl, value: supabaseUrl);
    await _storage.write(key: _keySupabaseAnonKey, value: supabaseAnonKey);
    if (openAiKey != null) await _storage.write(key: _keyOpenAiKey, value: openAiKey);
    if (backendUrl != null) await _storage.write(key: _keyBackendUrl, value: backendUrl);

    _supabaseUrl = supabaseUrl;
    _supabaseAnonKey = supabaseAnonKey;
    _openAiKey = openAiKey;
    _backendUrl = backendUrl;
  }

  Future<void> clearConfig() async {
    await _storage.deleteAll();
    _supabaseUrl = null;
    _supabaseAnonKey = null;
    _openAiKey = null;
    _backendUrl = null;
  }
}
