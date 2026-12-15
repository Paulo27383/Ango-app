class LocalModelInfo {
  const LocalModelInfo({
    required this.id,
    required this.displayName,
    required this.fileName,
    required this.approximateSizeMb,
    required this.format,
  });

  final String id;
  final String displayName;
  final String fileName;
  final int approximateSizeMb;
  final String format;

  static const selected = LocalModelInfo(
    id: 'smollm2-360m-instruct-q4-k-m',
    displayName: 'SmolLM2 360M Instruct',
    fileName: 'smollm2-360m-instruct-q4_k_m.gguf',
    approximateSizeMb: 271,
    format: 'GGUF',
  );
}

enum ModelInstallStatus {
  notInstalled,
  downloading,
  verifying,
  ready,
  failed,
}
