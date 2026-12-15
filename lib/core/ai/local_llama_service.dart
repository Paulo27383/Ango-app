import 'package:llama_flutter_android/llama_flutter_android.dart';

import '../assistant/assistant_engine.dart';
import 'local_model_info.dart';

/// Android-only on-device inference for the selected GGUF model.
class LocalLlamaService implements AssistantProviderService {
  LocalLlamaService({LlamaController? controller})
      : _controller = controller ?? LlamaController();

  final LlamaController _controller;
  bool _isLoaded = false;

  Future<void> load(String modelPath) async {
    if (_isLoaded) return;

    // Conservative CPU settings for entry-level Android devices.
    await _controller.loadModel(
      modelPath: modelPath,
      threads: 2,
      contextSize: 1024,
      gpuLayers: 0,
    );
    _isLoaded = true;
  }

  @override
  Future<AssistantReply> answer(String prompt) async {
    if (!_isLoaded) {
      throw StateError('O modelo local ainda não foi instalado e carregado.');
    }

    final output = StringBuffer();
    await for (final token in _controller.generateChat(
      messages: [
        ChatMessage(
          role: 'system',
          content:
              'És a PODOLSKY AI. Responde em português claro, com precisão. '
              'Se não souberes, admite. Não inventes factos.',
        ),
        ChatMessage(role: 'user', content: prompt),
      ],
      template: 'chatml',
      maxTokens: 256,
      temperature: 0.65,
    )) {
      output.write(token);
    }

    final text = output.toString().trim();
    if (text.isEmpty) {
      throw StateError('O modelo local não produziu uma resposta.');
    }
    return AssistantReply(text: text);
  }

  Future<void> unload() async {
    if (!_isLoaded) return;
    await _controller.dispose();
    _isLoaded = false;
  }

  bool get isLoaded => _isLoaded;
}
