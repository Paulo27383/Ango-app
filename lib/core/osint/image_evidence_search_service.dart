import '../assistant/assistant_engine.dart';

/// Runs a clearly labelled text search using a visual description.
/// This is not pixel matching or reverse-image search.
class ImageEvidenceSearchService {
  ImageEvidenceSearchService({
    required Future<AssistantReply> Function(String query) search,
  }) : _search = search;

  final Future<AssistantReply> Function(String query) _search;

  static String buildQuery(String visualDescription) {
    final firstParagraph = visualDescription
        .split(RegExp(r'[\r\n]+'))
        .first
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    if (firstParagraph.length < 12) {
      throw ArgumentError('A descrição visual é demasiado curta para pesquisar.');
    }
    final bounded = firstParagraph.length > 240
        ? firstParagraph.substring(0, 240)
        : firstParagraph;
    return 'fotografia imagem $bounded';
  }

  Future<AssistantReply> searchDescription(String visualDescription) {
    return _search(buildQuery(visualDescription));
  }
}
