import 'package:flutter_test/flutter_test.dart';
import 'package:podolsky/core/memory/conversation_store.dart';

void main() {
  test('conversation message preserves text, date and source URLs', () {
    final original = ConversationMessage(
      role: 'assistant',
      content: 'Resposta com fontes',
      createdAt: DateTime.utc(2026, 12, 15, 12),
      sources: [Uri.https('example.com', '/artigo')],
    );

    final restored = ConversationMessage.fromMap(original.toMap());

    expect(restored.role, original.role);
    expect(restored.content, original.content);
    expect(restored.createdAt, original.createdAt);
    expect(restored.sources, original.sources);
  });
}
