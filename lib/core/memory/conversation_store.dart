import 'dart:convert';

import 'package:path/path.dart' as p;
import 'package:sqflite/sqflite.dart';

class ConversationMessage {
  const ConversationMessage({
    required this.role,
    required this.content,
    required this.createdAt,
    this.sources = const <Uri>[],
  });

  final String role;
  final String content;
  final DateTime createdAt;
  final List<Uri> sources;

  Map<String, Object?> toMap() => {
        'role': role,
        'content': content,
        'created_at': createdAt.millisecondsSinceEpoch,
        'sources': jsonEncode(sources.map((source) => source.toString()).toList()),
      };

  factory ConversationMessage.fromMap(Map<String, Object?> map) {
    final encoded = (map['sources'] as String?) ?? '[]';
    final decoded = jsonDecode(encoded) as List<dynamic>;
    return ConversationMessage(
      role: map['role'] as String,
      content: map['content'] as String,
      createdAt: DateTime.fromMillisecondsSinceEpoch(
        map['created_at'] as int,
      ),
      sources: decoded
          .whereType<String>()
          .map(Uri.tryParse)
          .whereType<Uri>()
          .toList(growable: false),
    );
  }
}

/// Private on-device conversation history. No cloud sync or network calls.
class ConversationStore {
  Database? _database;

  Future<Database> _open() async {
    if (_database != null) return _database!;
    final root = await getDatabasesPath();
    _database = await openDatabase(
      p.join(root, 'podolsky_memory.db'),
      version: 1,
      onCreate: (db, version) async {
        await db.execute('''
          CREATE TABLE messages (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            role TEXT NOT NULL,
            content TEXT NOT NULL,
            created_at INTEGER NOT NULL,
            sources TEXT NOT NULL DEFAULT '[]'
          )
        ''');
        await db.execute(
          'CREATE INDEX messages_created_at ON messages(created_at)',
        );
      },
    );
    return _database!;
  }

  Future<void> save(ConversationMessage message) async {
    final db = await _open();
    await db.insert('messages', message.toMap());
    await db.execute('''
      DELETE FROM messages
      WHERE id NOT IN (
        SELECT id FROM messages
        ORDER BY created_at DESC, id DESC
        LIMIT 2000
      )
    ''');
  }

  Future<List<ConversationMessage>> recent({int limit = 40}) async {
    final db = await _open();
    final rows = await db.query(
      'messages',
      orderBy: 'created_at DESC, id DESC',
      limit: limit,
    );
    return rows
        .map(ConversationMessage.fromMap)
        .toList()
        .reversed
        .toList(growable: false);
  }

  Future<void> clear() async {
    final db = await _open();
    await db.delete('messages');
  }

  Future<void> close() async {
    await _database?.close();
    _database = null;
  }
}
