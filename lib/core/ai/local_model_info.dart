class LocalModelInfo {
  const LocalModelInfo({
    required this.id,
    required this.displayName,
    required this.fileName,
    required this.approximateSizeMb,
    required this.format,
    required this.downloadUrl,
    required this.minimumFileBytes,
    required this.sha256,
  });

  final String id;
  final String displayName;
  final String fileName;
  final int approximateSizeMb;
  final String format;
  final Uri downloadUrl;
  final int minimumFileBytes;
  final String sha256;

  /// Smallest selected SmolLM2 360M GGUF quantization.
  /// Q2_K saves storage and RAM, with a noticeable quality trade-off.
  static final selected = LocalModelInfo(
    id: 'smollm2-360m-instruct-q2-k',
    displayName: 'SmolLM2 360M Instruct (Q2_K)',
    fileName: 'SmolLM2-360M-Instruct-Q2_K.gguf',
    approximateSizeMb: 219,
    format: 'GGUF',
    downloadUrl: Uri.parse(
      'https://huggingface.co/tensorblock/SmolLM2-360M-Instruct-GGUF/resolve/main/SmolLM2-360M-Instruct-Q2_K.gguf',
    ),
    minimumFileBytes: 200 * 1024 * 1024,
    // SHA-256 published in the Hugging Face Xet pointer metadata.
    sha256: 'a0426e69276621295cd49cd69e879c35df02c52af6d3523ff4e8fad882874903',
  );
}

enum ModelInstallStatus {
  notInstalled,
  downloading,
  verifying,
  ready,
  failed,
}
