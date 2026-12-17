class OsintResult {
  const OsintResult({required this.text, this.sources = const <Uri>[]});
  final String text;
  final List<Uri> sources;
}

typedef AssistantReply = OsintResult;
