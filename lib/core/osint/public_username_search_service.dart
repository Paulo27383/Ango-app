import '../assistant/assistant_engine.dart';

/// Searches only public, search-engine-indexed pages for a username.
/// It does not log in, enumerate private accounts, or query platform APIs.
class PublicUsernameSearchService {
  PublicUsernameSearchService({
    required Future<AssistantReply> Function(String query) search,
  }) : _search = search;

  final Future<AssistantReply> Function(String query) _search;

  static String buildQuery(String input) {
    final username = input.trim().replaceFirst(RegExp(r'^@'), '');
    if (!RegExp(r'^[a-zA-Z0-9._-]{2,40}$').hasMatch(username)) {
      throw ArgumentError('Nome de utilizador inválido.');
    }
    final sites = [
      'site:facebook.com',
      'site:instagram.com',
      'site:tiktok.com',
      'site:x.com OR site:twitter.com',
      'site:linkedin.com',
      'site:youtube.com',
      'site:reddit.com',
    ];
    return '("$username" OR "@$username") (${sites.join(' OR ')})';
  }

  Future<AssistantReply> search(String username) async {
    final reply = await _search(buildQuery(username));
    return AssistantReply(
      text: 'Pesquisa pública por nome de utilizador: @${username.replaceFirst(RegExp(r'^@'), '')}\n'
          '${reply.text}\n\n'
          'Nota: resultados indexados podem referir pessoas diferentes com nomes iguais. '
          'Confirma manualmente cada perfil e não assumas que duas contas pertencem à mesma pessoa.',
      sources: reply.sources,
    );
  }
}
