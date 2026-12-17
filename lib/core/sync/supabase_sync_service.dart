import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/models.dart';
import '../security/backup_crypto.dart';

class CloudAuthSession {
  final String accessToken;
  final String userId;
  final String email;

  const CloudAuthSession({
    required this.accessToken,
    required this.userId,
    required this.email,
  });
}

class CloudBackupMetadata {
  final int updatedAtMs;
  final int txCount;
  final bool hasPrevious;

  const CloudBackupMetadata({
    required this.updatedAtMs,
    required this.txCount,
    required this.hasPrevious,
  });
}

/// Zero-knowledge end-to-end encrypted sync client against a free Supabase project.
/// Reachable directly in Iran without Google/Firebase IP blocks.
class SupabaseCloudSyncService {
  final http.Client _client;
  CloudAuthSession? _session;

  SupabaseCloudSyncService({http.Client? client}) : _client = client ?? http.Client();

  CloudAuthSession? get session => _session;
  bool get isSignedIn => _session != null;

  String _cleanUrl(String url) => url.trim().replaceAll(RegExp(r'/+$'), '');

  Map<String, String> _headers(String anonKey, {String? bearer}) => <String, String>{
        'apikey': anonKey.trim(),
        'Content-Type': 'application/json',
        if (bearer != null) 'Authorization': 'Bearer $bearer',
      };

  Future<CloudAuthSession> signUp({
    required String supabaseUrl,
    required String anonKey,
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('${_cleanUrl(supabaseUrl)}/auth/v1/signup');
    final resp = await _client.post(
      uri,
      headers: _headers(anonKey),
      body: jsonEncode(<String, dynamic>{'email': email.trim(), 'password': password}),
    );
    final body = _decodeMap(resp.body);
    if (resp.statusCode >= 400) {
      throw Exception(body['msg'] ?? body['error_description'] ?? 'ثبت‌نام ناموفق بود');
    }
    final token = body['access_token'] as String?;
    final user = body['user'] as Map<String, dynamic>?;
    if (token == null || user == null) {
      throw Exception('حساب ساخته شد؛ در صورت نیاز به تایید ایمیل، ایمیل خود را بررسی و سپس وارد شوید.');
    }
    _session = CloudAuthSession(
      accessToken: token,
      userId: user['id'] as String,
      email: (user['email'] as String?) ?? email.trim(),
    );
    return _session!;
  }

  Future<CloudAuthSession> signIn({
    required String supabaseUrl,
    required String anonKey,
    required String email,
    required String password,
  }) async {
    final uri = Uri.parse('${_cleanUrl(supabaseUrl)}/auth/v1/token?grant_type=password');
    final resp = await _client.post(
      uri,
      headers: _headers(anonKey),
      body: jsonEncode(<String, dynamic>{'email': email.trim(), 'password': password}),
    );
    final body = _decodeMap(resp.body);
    if (resp.statusCode >= 400) {
      throw Exception(body['error_description'] ?? body['msg'] ?? 'ایمیل یا رمز عبور اشتباه است');
    }
    final user = body['user'] as Map<String, dynamic>;
    _session = CloudAuthSession(
      accessToken: body['access_token'] as String,
      userId: user['id'] as String,
      email: (user['email'] as String?) ?? email.trim(),
    );
    return _session!;
  }

  void signOut() {
    _session = null;
  }

  Future<CloudBackupMetadata?> fetchMetadata({
    required String supabaseUrl,
    required String anonKey,
  }) async {
    final s = _session;
    if (s == null) return null;
    final uri = Uri.parse(
      '${_cleanUrl(supabaseUrl)}/rest/v1/user_backups?user_id=eq.${s.userId}&select=updated_at_ms,tx_count,previous_payload',
    );
    final resp = await _client.get(uri, headers: _headers(anonKey, bearer: s.accessToken));
    if (resp.statusCode >= 400) return null;
    final list = jsonDecode(resp.body);
    if (list is! List || list.isEmpty) return null;
    final row = list.first as Map<String, dynamic>;
    return CloudBackupMetadata(
      updatedAtMs: (row['updated_at_ms'] as num?)?.toInt() ?? 0,
      txCount: (row['tx_count'] as num?)?.toInt() ?? 0,
      hasPrevious: row['previous_payload'] != null,
    );
  }

  Future<void> pushEncryptedBackup({
    required String supabaseUrl,
    required String anonKey,
    required TarazState state,
    required String encryptionPassphrase,
  }) async {
    final s = _session;
    if (s == null) throw Exception('ابتدا وارد حساب ابری شوید');
    if (encryptionPassphrase.length < 4) {
      throw Exception('برای امنیت ابری، رمز رمزنگاری حداقل ۴ کاراکتر الزامی است');
    }

    final base = _cleanUrl(supabaseUrl);
    final getUri = Uri.parse('$base/rest/v1/user_backups?user_id=eq.${s.userId}&select=payload');
    final curResp = await _client.get(getUri, headers: _headers(anonKey, bearer: s.accessToken));
    Map<String, dynamic>? previousPayload;
    if (curResp.statusCode < 400) {
      final rows = jsonDecode(curResp.body);
      if (rows is List && rows.isNotEmpty) {
        final first = rows.first as Map<String, dynamic>;
        if (first['payload'] is Map<String, dynamic>) {
          previousPayload = first['payload'] as Map<String, dynamic>;
        }
      }
    }

    final encrypted = await BackupCryptoService.encryptJson(state.toJson(), encryptionPassphrase);
    final now = DateTime.now().millisecondsSinceEpoch;

    final upsertUri = Uri.parse('$base/rest/v1/user_backups');
    final headers = _headers(anonKey, bearer: s.accessToken)
      ..['Prefer'] = 'resolution=merge-duplicates';
    final resp = await _client.post(
      upsertUri,
      headers: headers,
      body: jsonEncode(<String, dynamic>{
        'user_id': s.userId,
        'payload': encrypted,
        if (previousPayload != null) 'previous_payload': previousPayload,
        'tx_count': state.transactions.length,
        'updated_at_ms': now,
      }),
    );
    if (resp.statusCode >= 400) {
      throw Exception('خطا در ذخیره ابری (${resp.statusCode})');
    }
  }

  Future<TarazState> pullEncryptedBackup({
    required String supabaseUrl,
    required String anonKey,
    required String encryptionPassphrase,
    bool previousVersion = false,
  }) async {
    final s = _session;
    if (s == null) throw Exception('ابتدا وارد حساب ابری شوید');

    final col = previousVersion ? 'previous_payload' : 'payload';
    final uri = Uri.parse(
      '${_cleanUrl(supabaseUrl)}/rest/v1/user_backups?user_id=eq.${s.userId}&select=$col',
    );
    final resp = await _client.get(uri, headers: _headers(anonKey, bearer: s.accessToken));
    if (resp.statusCode >= 400) {
      throw Exception('دریافت پشتیبان ابری ناموفق بود (${resp.statusCode})');
    }
    final rows = jsonDecode(resp.body);
    if (rows is! List || rows.isEmpty) {
      throw Exception('پشتیبانی در ابر یافت نشد');
    }
    final envelope = (rows.first as Map<String, dynamic>)[col];
    if (envelope is! Map<String, dynamic>) {
      throw Exception('این نسخه پشتیبان در ابر موجود نیست');
    }
    final plainMap = await BackupCryptoService.decryptJson(envelope, encryptionPassphrase);
    return BackupCryptoService.validateAndParseState(plainMap);
  }

  Future<void> deleteCloudAccountAndData({
    required String supabaseUrl,
    required String anonKey,
  }) async {
    final s = _session;
    if (s == null) throw Exception('ابتدا وارد حساب ابری شوید');
    final uri = Uri.parse('${_cleanUrl(supabaseUrl)}/rest/v1/rpc/delete_own_account');
    final resp = await _client.post(uri, headers: _headers(anonKey, bearer: s.accessToken));
    if (resp.statusCode >= 400) {
      throw Exception('حذف حساب ابری انجام نشد (${resp.statusCode})');
    }
    _session = null;
  }

  Map<String, dynamic> _decodeMap(String raw) {
    try {
      final v = jsonDecode(raw);
      return v is Map<String, dynamic> ? v : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }
}
