import 'dart:convert';
import 'dart:math';

import 'package:flutter_secure_storage/flutter_secure_storage.dart';

class LocalMemoryEntry {
  const LocalMemoryEntry({
    required this.id,
    required this.content,
    required this.createdAt,
    required this.expiresAt,
  });

  final String id;
  final String content;
  final DateTime createdAt;
  final DateTime expiresAt;

  Map<String, Object?> toJson() => {
        'id': id,
        'content': content,
        'createdAt': createdAt.toUtc().toIso8601String(),
        'expiresAt': expiresAt.toUtc().toIso8601String(),
      };

  factory LocalMemoryEntry.fromJson(Map<String, dynamic> json) =>
      LocalMemoryEntry(
        id: json['id'] as String,
        content: json['content'] as String,
        createdAt: DateTime.parse(json['createdAt'] as String).toLocal(),
        expiresAt: DateTime.parse(json['expiresAt'] as String).toLocal(),
      );
}

/// Explicitly approved facts stored only in Android's secure key/value storage.
/// Conversation messages are never imported automatically.
class LocalMemoryStore {
  LocalMemoryStore({FlutterSecureStorage? storage})
      : _storage = storage ?? const FlutterSecureStorage();

  static const _key = 'podolsky.approved_memory.v1';
  static const _maxEntries = 100;
  final FlutterSecureStorage _storage;

  Future<List<LocalMemoryEntry>> list() async {
    final raw = await _storage.read(key: _key);
    if (raw == null || raw.isEmpty) return const [];
    final decoded = jsonDecode(raw) as List<dynamic>;
    final now = DateTime.now();
    final entries = decoded
        .map((item) => LocalMemoryEntry.fromJson(item as Map<String, dynamic>))
        .where((entry) => entry.expiresAt.isAfter(now))
        .toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    if (entries.length != decoded.length) {
      await _write(entries);
    }
    return entries;
  }

  Future<LocalMemoryEntry> saveWithConsent(
    String content, {
    required bool consent,
    Duration lifetime = const Duration(days: 30),
  }) async {
    if (!consent) {
      throw ArgumentError('É necessário consentimento explícito.');
    }
    final value = content.trim();
    if (value.isEmpty || value.length > 2000) {
      throw ArgumentError('A memória deve ter entre 1 e 2000 caracteres.');
    }
    if (lifetime <= Duration.zero || lifetime > const Duration(days: 365)) {
      throw ArgumentError('Prazo de validade inválido.');
    }
    final entries = await list();
    if (entries.length >= _maxEntries) {
      throw StateError('Limite de $_maxEntries memórias atingido.');
    }
    final now = DateTime.now();
    final id = List<int>.generate(16, (_) => Random.secure().nextInt(256))
        .map((byte) => byte.toRadixString(16).padLeft(2, '0'))
        .join();
    final entry = LocalMemoryEntry(
      id: id,
      content: value,
      createdAt: now,
      expiresAt: now.add(lifetime),
    );
    await _write([entry, ...entries]);
    return entry;
  }

  Future<void> delete(String id) async {
    final entries = await list();
    await _write(entries.where((entry) => entry.id != id).toList());
  }

  Future<void> clear() => _storage.delete(key: _key);

  Future<void> _write(List<LocalMemoryEntry> entries) =>
      _storage.write(
        key: _key,
        value: jsonEncode(entries.map((entry) => entry.toJson()).toList()),
      );
}
