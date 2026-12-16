import 'dart:async';

// Flutter 3.50 marks the umbrella Material library as deprecated during its package migration.
// Keep the stable Material widgets until the replacement package is available to this app.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';
import 'package:flutter_tts/flutter_tts.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:url_launcher/url_launcher.dart';

import 'core/agent/android_agent_service.dart';
import 'core/ai/local_llama_service.dart';
import 'core/assistant/assistant_engine.dart';
import 'core/ai/cloudflare_assistant_service.dart';
import 'core/assistant/assistant_request.dart';
import 'core/memory/conversation_store.dart';
import 'core/network/network_access.dart';
import 'core/osint/public_osint_lookup_service.dart';
import 'core/web/duckduckgo_search_service.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PodolskyApp());
}

class PodolskyApp extends StatelessWidget {
  const PodolskyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'PODOLSKY',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        brightness: Brightness.dark,
        scaffoldBackgroundColor: const Color(0xFF070A12),
        colorScheme: const ColorScheme.dark(
          primary: Color(0xFF8BE9FF),
          secondary: Color(0xFFB39DFF),
          surface: Color(0xFF101827),
        ),
        useMaterial3: true,
      ),
      home: const AssistantHomePage(),
    );
  }
}

enum AssistantState { idle, listening, thinking, speaking }

class AssistantHomePage extends StatefulWidget {
  const AssistantHomePage({
    super.key,
    this.initializeDeviceServices = true,
  });

  /// Allows widget tests to render the UI without invoking Android plugins.
  final bool initializeDeviceServices;

  @override
  State<AssistantHomePage> createState() => _AssistantHomePageState();
}

class _AssistantHomePageState extends State<AssistantHomePage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final LocalLlamaService _localService;
  late final DuckDuckGoSearchService _webService;
  late final AssistantEngine _engine;
  late final CloudflareAssistantService _cloudService;
  late final PublicOsintLookupService _osintService;

  final ConversationStore _memory = ConversationStore();
  final AndroidAgentService _agent = AndroidAgentService();
  final FlutterTts _tts = FlutterTts();
  final stt.SpeechToText _speech = stt.SpeechToText();
  final TextEditingController _messageController = TextEditingController();

  AssistantState _state = AssistantState.idle;
  List<ConversationMessage> _messages = [];
  String _modelStatus = 'Cérebro na nuvem: configura o token nas definições';
  bool _busy = false;
  bool _speechReady = false;
  bool _ttsSpeaking = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
    _localService = LocalLlamaService();
    _webService = DuckDuckGoSearchService();
    _cloudService = CloudflareAssistantService();
    _osintService = PublicOsintLookupService();
    _engine = AssistantEngine(
      router: const AssistantRequestRouter(),
      localService: _localService,
      webService: _webService,
      cloudService: _cloudService,
    );
    if (widget.initializeDeviceServices) {
      unawaited(_loadHistory());
// Cloud-only mode: no local model is loaded or downloaded.
    } else {
      _modelStatus = 'Serviços do dispositivo desativados no teste';
    }
    if (widget.initializeDeviceServices) {
      _tts.setCompletionHandler(() {
        if (mounted) setState(() => _ttsSpeaking = false);
      });
      _tts.setErrorHandler((_) {
        if (mounted) setState(() => _ttsSpeaking = false);
      });
    }
  }

  Future<void> _loadHistory() async {
    try {
      final history = await _memory.recent();
      if (mounted) setState(() => _messages = history);
    } catch (error) {
      if (mounted) {
        setState(() => _modelStatus = 'Memória local indisponível: $error');
      }
    }
  }

  Future<void> _saveMessage(ConversationMessage message) async {
    if (!widget.initializeDeviceServices) return;
    try {
      await _memory.save(message);
      if (mounted) {
        setState(() => _messages = [..._messages, message]);
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível guardar a conversa: $error')),
        );
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _messageController.dispose();
    _webService.dispose();
    _cloudService.dispose();
    _osintService.dispose();
    unawaited(_localService.unload());
    if (widget.initializeDeviceServices) {
      if (_speechReady) unawaited(_speech.stop());
      if (_ttsSpeaking) unawaited(_tts.stop());
      unawaited(_memory.close());
    }
    super.dispose();
  }

  String get _statusText {
    switch (_state) {
      case AssistantState.idle:
        return 'À tua espera';
      case AssistantState.listening:
        return 'A ouvir';
      case AssistantState.thinking:
        return 'A pensar';
      case AssistantState.speaking:
        return 'A responder';
    }
  }

  Future<bool> _hasInternet() => NetworkAccess.isAvailable();

  Future<bool> _confirmAction(AndroidActionProposal proposal) async {
    return await showDialog<bool>(
          context: context,
          builder: (dialogContext) => AlertDialog(
            title: const Text('Confirmar ação Android'),
            content: Text(
              '${proposal.description}.\n\n'
              'A PODOLSKY vai apenas abrir a aplicação correspondente. '
              'Não fará chamadas nem enviará mensagens por ti.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext, false),
                child: const Text('Cancelar'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, true),
                child: const Text('Confirmar e abrir'),
              ),
            ],
          ),
        ) ??
        false;
  }

  Future<void> _sendText() async {
    final message = _messageController.text.trim();
    if (message.isEmpty || _busy) return;
    FocusScope.of(context).unfocus();
    _messageController.clear();

    setState(() {
      _busy = true;
      _state = AssistantState.thinking;
    });

    final contextHistory = _messages
        .where((item) => item.role == 'user' || item.role == 'assistant')
        .toList(growable: false);
    final recentContext = contextHistory.length > 6
        ? contextHistory.skip(contextHistory.length - 6)
        : contextHistory;

    await _saveMessage(
      ConversationMessage(
        role: 'user',
        content: message,
        createdAt: DateTime.now(),
      ),
    );

    final normalizedCommand = message.toLowerCase().trim();
    if (normalizedCommand == 'diagnóstico' ||
        normalizedCommand == 'diagnostico' ||
        normalizedCommand == 'verifica o sistema' ||
        normalizedCommand == 'estado da podolsky') {
      String report;
      try {
        report = await _cloudService.diagnostics();
      } catch (error) {
        report = 'Não foi possível concluir o diagnóstico: $error';
      }
      await _saveMessage(
        ConversationMessage(
          role: 'assistant',
          content: report,
          createdAt: DateTime.now(),
        ),
      );
      if (mounted) {
        setState(() {
          _busy = false;
          _state = AssistantState.idle;
        });
      }
      return;
    }

    final domainCommand = RegExp(
      r'^(?:consulta(?:\s+dns)?|analisa|investiga|verifica)\s+(?:o\s+)?dom[ií]nio\s+([^\s]+)$',
      caseSensitive: false,
    ).firstMatch(message.trim());
    final dnsCommand = RegExp(
      r'^(?:consulta\s+dns|analisa\s+dns|dns\s+de)\s+([^\s]+)$',
      caseSensitive: false,
    ).firstMatch(message.trim());
    final ipCommand = RegExp(
      r'^(?:consulta|analisa|investiga|verifica)\s+(?:o\s+)?ip\s+([^\s]+)$',
      caseSensitive: false,
    ).firstMatch(message.trim());
    if (domainCommand != null || dnsCommand != null || ipCommand != null) {
      try {
        final result = ipCommand != null
            ? await _osintService.lookupIp(ipCommand.group(1)!)
            : await _osintService.lookupDomain(
                (domainCommand ?? dnsCommand)!.group(1)!,
              );
        await _saveMessage(
          ConversationMessage(
            role: 'assistant',
            content: result.text,
            createdAt: DateTime.now(),
            sources: result.sources,
          ),
        );
      } catch (error) {
        await _saveMessage(
          ConversationMessage(
            role: 'assistant',
            content: 'A consulta OSINT não foi concluída: $error',
            createdAt: DateTime.now(),
          ),
        );
      }
      if (mounted) {
        setState(() {
          _busy = false;
          _state = AssistantState.idle;
        });
      }
      return;
    }

    final proposal = _agent.propose(message);
    if (proposal != null) {
      try {
        final confirmed = await _confirmAction(proposal);
        if (confirmed) {
          final needsInternet = proposal.type == AndroidActionType.maps ||
              proposal.type == AndroidActionType.website;
          final internetAvailable = !needsInternet || await _hasInternet();
          final opened = internetAvailable
              ? await _agent.execute(proposal)
              : false;
          await _saveMessage(
            ConversationMessage(
              role: 'assistant',
              content: !internetAvailable
                  ? 'Ação bloqueada: não existe ligação à Internet. Liga o Wi-Fi ou os dados móveis.'
                  : opened
                      ? 'Ação autorizada: ${proposal.description}.'
                      : 'O Android não conseguiu abrir a aplicação solicitada.',
              createdAt: DateTime.now(),
            ),
          );
        } else {
          await _saveMessage(
            ConversationMessage(
              role: 'assistant',
              content: 'Ação cancelada. Não foi executada nenhuma operação.',
              createdAt: DateTime.now(),
            ),
          );
        }
      } catch (error) {
        await _saveMessage(
          ConversationMessage(
            role: 'assistant',
            content: 'Não foi possível executar a ação: $error',
            createdAt: DateTime.now(),
          ),
        );
      }
      if (mounted) {
        setState(() {
          _busy = false;
          _state = AssistantState.idle;
        });
      }
      return;
    }

    try {
      final reply = await _engine.respond(
        AssistantRequest(
          text: message,
          allowWebSearch: true,
          history: recentContext
              .map(
                (item) => AssistantContextMessage(
                  role: item.role,
                  content: item.content,
                ),
              )
              .toList(growable: false),
        ),
      );
      final assistantMessage = ConversationMessage(
        role: 'assistant',
        content: reply.text,
        createdAt: DateTime.now(),
        sources: reply.sources,
      );
      await _saveMessage(assistantMessage);
      if (!mounted) return;
      setState(() {
        _state = AssistantState.speaking;
        _busy = false;
      });
      if (reply.usedFallback) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'A pesquisa online não ficou disponível; foi usada a resposta local.',
            ),
          ),
        );
      }
    } catch (error) {
      final messageText = error.toString().contains('ligação à Internet')
          ? 'Não existe ligação à Internet. Liga o Wi-Fi ou os dados móveis e tenta novamente.'
          : 'Não consegui obter resposta do cérebro na nuvem. Verifica o token, '
              'a ligação à Internet e a quota gratuita. Não existe fallback pago.\n\n'
              'Detalhe: $error';
      await _saveMessage(
        ConversationMessage(
          role: 'assistant',
          content: messageText,
          createdAt: DateTime.now(),
        ),
      );
      if (!mounted) return;
      setState(() {
        _state = AssistantState.idle;
        _busy = false;
      });
    }
  }

  Future<void> _toggleListening() async {
    if (_speech.isListening) {
      await _speech.stop();
      if (mounted) setState(() => _state = AssistantState.idle);
      return;
    }

    try {
      // Android may use an installed offline recognizer or a network service.
      // Do not block microphone use merely because the device is offline.
      if (!_speechReady) {
        _speechReady = await _speech.initialize(
          onStatus: (status) {
            if (!mounted) return;
            setState(() {
              _state = status == 'listening'
                  ? AssistantState.listening
                  : AssistantState.idle;
            });
          },
          onError: (error) {
            if (!mounted) return;
            setState(() => _state = AssistantState.idle);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Reconhecimento de voz: ${error.errorMsg}')),
            );
          },
        );
      }
      if (!_speechReady) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('O reconhecimento de voz não está disponível neste aparelho.'),
            ),
          );
        }
        return;
      }
      String? portugueseLocale;
      for (final locale in await _speech.locales()) {
        if (locale.localeId.toLowerCase().startsWith('pt')) {
          portugueseLocale = locale.localeId;
          break;
        }
      }
      final internetAvailable = await _hasInternet();
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          localeId: portugueseLocale,
          onDevice: !internetAvailable,
        ),
        onResult: (result) {
          if (!mounted) return;
          setState(() {
            _messageController.text = result.recognizedWords;
            _messageController.selection = TextSelection.collapsed(
              offset: _messageController.text.length,
            );
          });
        },
      );
      if (mounted) setState(() => _state = AssistantState.listening);
    } catch (error) {
      if (mounted) {
        setState(() => _state = AssistantState.idle);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível iniciar o microfone: $error')),
        );
      }
    }
  }

  String get _latestAssistantText {
    for (final message in _messages.reversed) {
      if (message.role == 'assistant') return message.content;
    }
    return '';
  }

  Future<void> _toggleSpeechOutput() async {
    if (_ttsSpeaking) {
      await _tts.stop();
      if (mounted) setState(() => _ttsSpeaking = false);
      return;
    }
    final text = _latestAssistantText;
    if (text.isEmpty) return;
    try {
      // Android TTS engines can use a downloaded offline voice or a network voice.
      // Let the installed system engine decide; do not require Internet here.
      await _tts.setLanguage('pt-PT');
      await _tts.setSpeechRate(0.48);
      if (mounted) setState(() => _ttsSpeaking = true);
      await _tts.speak(text);
    } catch (error) {
      if (mounted) {
        setState(() => _ttsSpeaking = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Síntese de voz indisponível: $error')),
        );
      }
    }
  }

  Future<void> _clearMemory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Apagar memória local?'),
        content: const Text(
          'Isto apaga o histórico de conversas guardado neste telefone. '
          'A ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Apagar histórico'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _memory.clear();
    if (mounted) setState(() => _messages = []);
  }

  Future<void> _configureCloudToken() async {
    final controller = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Acesso ao cérebro na nuvem'),
        content: TextField(
          controller: controller,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(
            labelText: 'Token PODOLSKY',
            hintText: 'Cola o token criado no Cloudflare',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Guardar com segurança'),
          ),
        ],
      ),
    );
    if (saved == true) {
      try {
        await _cloudService.saveToken(controller.text);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Token guardado no armazenamento protegido do Android.')),
          );
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Não foi possível guardar o token: $error')),
          );
        }
      }
    }
    controller.dispose();
  }

  void _showSettings() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF101827),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'PODOLSKY',
                style: TextStyle(letterSpacing: 2, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 14),
              Text(_modelStatus, style: const TextStyle(color: Color(0xFFB7C8DA))),
              const SizedBox(height: 14),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.cloud_outlined),
                title: const Text('Configurar cérebro na nuvem'),
                subtitle: const Text('Guardar token de acesso protegido no Android'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _configureCloudToken();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.delete_outline),
                title: const Text('Apagar memória local'),
                subtitle: const Text('Remove o histórico guardado neste telefone'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _clearMemory();
                },
              ),
              const Text(
                'A PODOLSKY usa o cérebro na nuvem. As mensagens são enviadas ao Cloudflare AI. '
                'O reconhecimento de voz usa o serviço do Android e pode enviar áudio '
                'para reconhecimento online, consumindo dados móveis. A síntese de voz '
                'depende da voz instalada e pode funcionar offline ou online.',
                style: TextStyle(fontSize: 12, color: Color(0xFF8292A8)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _messageBubble(ConversationMessage message) {
    final isUser = message.role == 'user';
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.88,
        ),
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isUser ? const Color(0xFF1B3450) : const Color(0xFF111B2A),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0x334F7799)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              message.content,
              style: const TextStyle(height: 1.5, fontSize: 16),
            ),
            if (message.sources.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text(
                'Fontes',
                style: TextStyle(
                  color: Color(0xFF8BE9FF),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              for (final source in message.sources)
                TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    alignment: Alignment.centerLeft,
                  ),
                  onPressed: () => launchUrl(
                    source,
                    mode: LaunchMode.externalApplication,
                  ),
                  child: Text(
                    source.host,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.12),
                      radius: 0.9,
                      colors: [
                        const Color(0xFF14263D).withValues(alpha: 0.55),
                        const Color(0xFF070A12),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 16, 0),
                  child: Row(
                    children: [
                      const Text(
                        'PODOLSKY',
                        style: TextStyle(
                          letterSpacing: 4,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Ouvir última resposta',
                        onPressed: _messages.any((m) => m.role == 'assistant')
                            ? _toggleSpeechOutput
                            : null,
                        icon: Icon(
                          _ttsSpeaking ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Definições',
                        onPressed: _showSettings,
                        icon: const Icon(Icons.tune_rounded),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: 290,
                  height: 290,
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) => CustomPaint(
                      painter: WavePainter(
                        progress: _controller.value,
                        state: _state,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Text(
                    _statusText,
                    key: ValueKey(_statusText),
                    style: const TextStyle(
                      fontSize: 17,
                      letterSpacing: 1.2,
                      color: Color(0xFFDCEBFA),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'A tua assistente, num só lugar.',
                  style: TextStyle(color: Color(0xFF8292A8), fontSize: 13),
                ),
                if (_messages.isNotEmpty)
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) =>
                          _messageBubble(_messages[index]),
                    ),
                  )
                else
                  const Spacer(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
                  child: Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: _speech.isListening ? 'Parar de ouvir' : 'Falar',
                        onPressed: _busy ? null : _toggleListening,
                        icon: Icon(
                          _speech.isListening
                              ? Icons.mic_rounded
                              : Icons.mic_none_rounded,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _messageController,
                          textInputAction: TextInputAction.send,
                          minLines: 1,
                          maxLines: 4,
                          onSubmitted: (_) => _sendText(),
                          decoration: InputDecoration(
                            hintText: 'Escreve ou fala uma mensagem…',
                            filled: true,
                            fillColor: const Color(0xFF111B2A),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 14,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(28),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Enviar',
                        onPressed: _busy ? null : _sendText,
                        icon: const Icon(Icons.arrow_upward_rounded),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class WavePainter extends CustomPainter {
  WavePainter({required this.progress, required this.state});

  final double progress;
  final AssistantState state;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final intensity = switch (state) {
      AssistantState.idle => 0.55,
      AssistantState.listening => 1.0,
      AssistantState.thinking => 0.78,
      AssistantState.speaking => 0.92,
    };

    for (var ring = 0; ring < 7; ring++) {
      final phase = (progress * 2 * 3.141592653589793) + ring * 0.72;
      final base = 42.0 + ring * 13.0;
      final pulse = (1 + _sin(phase)) * 7 * intensity;
      final radius = base + pulse;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ring == 0 ? 2.2 : 1.15
        ..color = Color.lerp(
          const Color(0xFF73E5FF),
          const Color(0xFFB49AFF),
          ring / 6,
        )!.withValues(alpha: (0.34 - ring * 0.035) * intensity);
      canvas.drawCircle(center, radius, paint);
    }

    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF8BE9FF).withValues(alpha: 0.28 * intensity),
          const Color(0xFF8BE9FF).withValues(alpha: 0.02),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: 78));
    canvas.drawCircle(center, 78, glow);

    final core = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xFFB7F4FF), Color(0xFF5A9EC4), Color(0xFF263B67)],
      ).createShader(Rect.fromCircle(center: center, radius: 19));
    canvas.drawCircle(center, 17 + 2 * intensity * _sin(progress * 6.28), core);
  }

  double _sin(double value) {
    final x = value % (2 * 3.141592653589793);
    final y = x > 3.141592653589793 ? x - 2 * 3.141592653589793 : x;
    final y2 = y * y;
    return y * (1 - y2 / 6 + y2 * y2 / 120);
  }

  @override
  bool shouldRepaint(covariant WavePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.state != state;
}
,
      caseSensitive: false,
    ).firstMatch(message.trim());
    final dnsCommand = RegExp(
      r'^(?:consulta\\s+dns|analisa\\s+dns|dns\\s+de)\\s+([^\\s]+)
    if (proposal != null) {
      try {
        final confirmed = await _confirmAction(proposal);
        if (confirmed) {
          final needsInternet = proposal.type == AndroidActionType.maps ||
              proposal.type == AndroidActionType.website;
          final internetAvailable = !needsInternet || await _hasInternet();
          final opened = internetAvailable
              ? await _agent.execute(proposal)
              : false;
          await _saveMessage(
            ConversationMessage(
              role: 'assistant',
              content: !internetAvailable
                  ? 'Ação bloqueada: não existe ligação à Internet. Liga o Wi-Fi ou os dados móveis.'
                  : opened
                      ? 'Ação autorizada: ${proposal.description}.'
                      : 'O Android não conseguiu abrir a aplicação solicitada.',
              createdAt: DateTime.now(),
            ),
          );
        } else {
          await _saveMessage(
            ConversationMessage(
              role: 'assistant',
              content: 'Ação cancelada. Não foi executada nenhuma operação.',
              createdAt: DateTime.now(),
            ),
          );
        }
      } catch (error) {
        await _saveMessage(
          ConversationMessage(
            role: 'assistant',
            content: 'Não foi possível executar a ação: $error',
            createdAt: DateTime.now(),
          ),
        );
      }
      if (mounted) {
        setState(() {
          _busy = false;
          _state = AssistantState.idle;
        });
      }
      return;
    }

    try {
      final reply = await _engine.respond(
        AssistantRequest(
          text: message,
          allowWebSearch: true,
          history: recentContext
              .map(
                (item) => AssistantContextMessage(
                  role: item.role,
                  content: item.content,
                ),
              )
              .toList(growable: false),
        ),
      );
      final assistantMessage = ConversationMessage(
        role: 'assistant',
        content: reply.text,
        createdAt: DateTime.now(),
        sources: reply.sources,
      );
      await _saveMessage(assistantMessage);
      if (!mounted) return;
      setState(() {
        _state = AssistantState.speaking;
        _busy = false;
      });
      if (reply.usedFallback) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'A pesquisa online não ficou disponível; foi usada a resposta local.',
            ),
          ),
        );
      }
    } catch (error) {
      final messageText = error.toString().contains('ligação à Internet')
          ? 'Não existe ligação à Internet. Liga o Wi-Fi ou os dados móveis e tenta novamente.'
          : 'Não consegui obter resposta do cérebro na nuvem. Verifica o token, '
              'a ligação à Internet e a quota gratuita. Não existe fallback pago.\n\n'
              'Detalhe: $error';
      await _saveMessage(
        ConversationMessage(
          role: 'assistant',
          content: messageText,
          createdAt: DateTime.now(),
        ),
      );
      if (!mounted) return;
      setState(() {
        _state = AssistantState.idle;
        _busy = false;
      });
    }
  }

  Future<void> _toggleListening() async {
    if (_speech.isListening) {
      await _speech.stop();
      if (mounted) setState(() => _state = AssistantState.idle);
      return;
    }

    try {
      // Android may use an installed offline recognizer or a network service.
      // Do not block microphone use merely because the device is offline.
      if (!_speechReady) {
        _speechReady = await _speech.initialize(
          onStatus: (status) {
            if (!mounted) return;
            setState(() {
              _state = status == 'listening'
                  ? AssistantState.listening
                  : AssistantState.idle;
            });
          },
          onError: (error) {
            if (!mounted) return;
            setState(() => _state = AssistantState.idle);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Reconhecimento de voz: ${error.errorMsg}')),
            );
          },
        );
      }
      if (!_speechReady) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('O reconhecimento de voz não está disponível neste aparelho.'),
            ),
          );
        }
        return;
      }
      String? portugueseLocale;
      for (final locale in await _speech.locales()) {
        if (locale.localeId.toLowerCase().startsWith('pt')) {
          portugueseLocale = locale.localeId;
          break;
        }
      }
      final internetAvailable = await _hasInternet();
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          localeId: portugueseLocale,
          onDevice: !internetAvailable,
        ),
        onResult: (result) {
          if (!mounted) return;
          setState(() {
            _messageController.text = result.recognizedWords;
            _messageController.selection = TextSelection.collapsed(
              offset: _messageController.text.length,
            );
          });
        },
      );
      if (mounted) setState(() => _state = AssistantState.listening);
    } catch (error) {
      if (mounted) {
        setState(() => _state = AssistantState.idle);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível iniciar o microfone: $error')),
        );
      }
    }
  }

  String get _latestAssistantText {
    for (final message in _messages.reversed) {
      if (message.role == 'assistant') return message.content;
    }
    return '';
  }

  Future<void> _toggleSpeechOutput() async {
    if (_ttsSpeaking) {
      await _tts.stop();
      if (mounted) setState(() => _ttsSpeaking = false);
      return;
    }
    final text = _latestAssistantText;
    if (text.isEmpty) return;
    try {
      // Android TTS engines can use a downloaded offline voice or a network voice.
      // Let the installed system engine decide; do not require Internet here.
      await _tts.setLanguage('pt-PT');
      await _tts.setSpeechRate(0.48);
      if (mounted) setState(() => _ttsSpeaking = true);
      await _tts.speak(text);
    } catch (error) {
      if (mounted) {
        setState(() => _ttsSpeaking = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Síntese de voz indisponível: $error')),
        );
      }
    }
  }

  Future<void> _clearMemory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Apagar memória local?'),
        content: const Text(
          'Isto apaga o histórico de conversas guardado neste telefone. '
          'A ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Apagar histórico'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _memory.clear();
    if (mounted) setState(() => _messages = []);
  }

  Future<void> _configureCloudToken() async {
    final controller = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Acesso ao cérebro na nuvem'),
        content: TextField(
          controller: controller,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(
            labelText: 'Token PODOLSKY',
            hintText: 'Cola o token criado no Cloudflare',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Guardar com segurança'),
          ),
        ],
      ),
    );
    if (saved == true) {
      try {
        await _cloudService.saveToken(controller.text);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Token guardado no armazenamento protegido do Android.')),
          );
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Não foi possível guardar o token: $error')),
          );
        }
      }
    }
    controller.dispose();
  }

  void _showSettings() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF101827),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'PODOLSKY',
                style: TextStyle(letterSpacing: 2, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 14),
              Text(_modelStatus, style: const TextStyle(color: Color(0xFFB7C8DA))),
              const SizedBox(height: 14),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.cloud_outlined),
                title: const Text('Configurar cérebro na nuvem'),
                subtitle: const Text('Guardar token de acesso protegido no Android'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _configureCloudToken();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.delete_outline),
                title: const Text('Apagar memória local'),
                subtitle: const Text('Remove o histórico guardado neste telefone'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _clearMemory();
                },
              ),
              const Text(
                'A PODOLSKY usa o cérebro na nuvem. As mensagens são enviadas ao Cloudflare AI. '
                'O reconhecimento de voz usa o serviço do Android e pode enviar áudio '
                'para reconhecimento online, consumindo dados móveis. A síntese de voz '
                'depende da voz instalada e pode funcionar offline ou online.',
                style: TextStyle(fontSize: 12, color: Color(0xFF8292A8)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _messageBubble(ConversationMessage message) {
    final isUser = message.role == 'user';
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.88,
        ),
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isUser ? const Color(0xFF1B3450) : const Color(0xFF111B2A),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0x334F7799)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              message.content,
              style: const TextStyle(height: 1.5, fontSize: 16),
            ),
            if (message.sources.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text(
                'Fontes',
                style: TextStyle(
                  color: Color(0xFF8BE9FF),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              for (final source in message.sources)
                TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    alignment: Alignment.centerLeft,
                  ),
                  onPressed: () => launchUrl(
                    source,
                    mode: LaunchMode.externalApplication,
                  ),
                  child: Text(
                    source.host,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.12),
                      radius: 0.9,
                      colors: [
                        const Color(0xFF14263D).withValues(alpha: 0.55),
                        const Color(0xFF070A12),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 16, 0),
                  child: Row(
                    children: [
                      const Text(
                        'PODOLSKY',
                        style: TextStyle(
                          letterSpacing: 4,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Ouvir última resposta',
                        onPressed: _messages.any((m) => m.role == 'assistant')
                            ? _toggleSpeechOutput
                            : null,
                        icon: Icon(
                          _ttsSpeaking ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Definições',
                        onPressed: _showSettings,
                        icon: const Icon(Icons.tune_rounded),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: 290,
                  height: 290,
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) => CustomPaint(
                      painter: WavePainter(
                        progress: _controller.value,
                        state: _state,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Text(
                    _statusText,
                    key: ValueKey(_statusText),
                    style: const TextStyle(
                      fontSize: 17,
                      letterSpacing: 1.2,
                      color: Color(0xFFDCEBFA),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'A tua assistente, num só lugar.',
                  style: TextStyle(color: Color(0xFF8292A8), fontSize: 13),
                ),
                if (_messages.isNotEmpty)
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) =>
                          _messageBubble(_messages[index]),
                    ),
                  )
                else
                  const Spacer(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
                  child: Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: _speech.isListening ? 'Parar de ouvir' : 'Falar',
                        onPressed: _busy ? null : _toggleListening,
                        icon: Icon(
                          _speech.isListening
                              ? Icons.mic_rounded
                              : Icons.mic_none_rounded,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _messageController,
                          textInputAction: TextInputAction.send,
                          minLines: 1,
                          maxLines: 4,
                          onSubmitted: (_) => _sendText(),
                          decoration: InputDecoration(
                            hintText: 'Escreve ou fala uma mensagem…',
                            filled: true,
                            fillColor: const Color(0xFF111B2A),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 14,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(28),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Enviar',
                        onPressed: _busy ? null : _sendText,
                        icon: const Icon(Icons.arrow_upward_rounded),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class WavePainter extends CustomPainter {
  WavePainter({required this.progress, required this.state});

  final double progress;
  final AssistantState state;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final intensity = switch (state) {
      AssistantState.idle => 0.55,
      AssistantState.listening => 1.0,
      AssistantState.thinking => 0.78,
      AssistantState.speaking => 0.92,
    };

    for (var ring = 0; ring < 7; ring++) {
      final phase = (progress * 2 * 3.141592653589793) + ring * 0.72;
      final base = 42.0 + ring * 13.0;
      final pulse = (1 + _sin(phase)) * 7 * intensity;
      final radius = base + pulse;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ring == 0 ? 2.2 : 1.15
        ..color = Color.lerp(
          const Color(0xFF73E5FF),
          const Color(0xFFB49AFF),
          ring / 6,
        )!.withValues(alpha: (0.34 - ring * 0.035) * intensity);
      canvas.drawCircle(center, radius, paint);
    }

    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF8BE9FF).withValues(alpha: 0.28 * intensity),
          const Color(0xFF8BE9FF).withValues(alpha: 0.02),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: 78));
    canvas.drawCircle(center, 78, glow);

    final core = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xFFB7F4FF), Color(0xFF5A9EC4), Color(0xFF263B67)],
      ).createShader(Rect.fromCircle(center: center, radius: 19));
    canvas.drawCircle(center, 17 + 2 * intensity * _sin(progress * 6.28), core);
  }

  double _sin(double value) {
    final x = value % (2 * 3.141592653589793);
    final y = x > 3.141592653589793 ? x - 2 * 3.141592653589793 : x;
    final y2 = y * y;
    return y * (1 - y2 / 6 + y2 * y2 / 120);
  }

  @override
  bool shouldRepaint(covariant WavePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.state != state;
}
,
      caseSensitive: false,
    ).firstMatch(message.trim());
    final ipCommand = RegExp(
      r'^(?:consulta|analisa|investiga|verifica)\\s+(?:o\\s+)?ip\\s+([^\\s]+)
    if (proposal != null) {
      try {
        final confirmed = await _confirmAction(proposal);
        if (confirmed) {
          final needsInternet = proposal.type == AndroidActionType.maps ||
              proposal.type == AndroidActionType.website;
          final internetAvailable = !needsInternet || await _hasInternet();
          final opened = internetAvailable
              ? await _agent.execute(proposal)
              : false;
          await _saveMessage(
            ConversationMessage(
              role: 'assistant',
              content: !internetAvailable
                  ? 'Ação bloqueada: não existe ligação à Internet. Liga o Wi-Fi ou os dados móveis.'
                  : opened
                      ? 'Ação autorizada: ${proposal.description}.'
                      : 'O Android não conseguiu abrir a aplicação solicitada.',
              createdAt: DateTime.now(),
            ),
          );
        } else {
          await _saveMessage(
            ConversationMessage(
              role: 'assistant',
              content: 'Ação cancelada. Não foi executada nenhuma operação.',
              createdAt: DateTime.now(),
            ),
          );
        }
      } catch (error) {
        await _saveMessage(
          ConversationMessage(
            role: 'assistant',
            content: 'Não foi possível executar a ação: $error',
            createdAt: DateTime.now(),
          ),
        );
      }
      if (mounted) {
        setState(() {
          _busy = false;
          _state = AssistantState.idle;
        });
      }
      return;
    }

    try {
      final reply = await _engine.respond(
        AssistantRequest(
          text: message,
          allowWebSearch: true,
          history: recentContext
              .map(
                (item) => AssistantContextMessage(
                  role: item.role,
                  content: item.content,
                ),
              )
              .toList(growable: false),
        ),
      );
      final assistantMessage = ConversationMessage(
        role: 'assistant',
        content: reply.text,
        createdAt: DateTime.now(),
        sources: reply.sources,
      );
      await _saveMessage(assistantMessage);
      if (!mounted) return;
      setState(() {
        _state = AssistantState.speaking;
        _busy = false;
      });
      if (reply.usedFallback) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'A pesquisa online não ficou disponível; foi usada a resposta local.',
            ),
          ),
        );
      }
    } catch (error) {
      final messageText = error.toString().contains('ligação à Internet')
          ? 'Não existe ligação à Internet. Liga o Wi-Fi ou os dados móveis e tenta novamente.'
          : 'Não consegui obter resposta do cérebro na nuvem. Verifica o token, '
              'a ligação à Internet e a quota gratuita. Não existe fallback pago.\n\n'
              'Detalhe: $error';
      await _saveMessage(
        ConversationMessage(
          role: 'assistant',
          content: messageText,
          createdAt: DateTime.now(),
        ),
      );
      if (!mounted) return;
      setState(() {
        _state = AssistantState.idle;
        _busy = false;
      });
    }
  }

  Future<void> _toggleListening() async {
    if (_speech.isListening) {
      await _speech.stop();
      if (mounted) setState(() => _state = AssistantState.idle);
      return;
    }

    try {
      // Android may use an installed offline recognizer or a network service.
      // Do not block microphone use merely because the device is offline.
      if (!_speechReady) {
        _speechReady = await _speech.initialize(
          onStatus: (status) {
            if (!mounted) return;
            setState(() {
              _state = status == 'listening'
                  ? AssistantState.listening
                  : AssistantState.idle;
            });
          },
          onError: (error) {
            if (!mounted) return;
            setState(() => _state = AssistantState.idle);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Reconhecimento de voz: ${error.errorMsg}')),
            );
          },
        );
      }
      if (!_speechReady) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('O reconhecimento de voz não está disponível neste aparelho.'),
            ),
          );
        }
        return;
      }
      String? portugueseLocale;
      for (final locale in await _speech.locales()) {
        if (locale.localeId.toLowerCase().startsWith('pt')) {
          portugueseLocale = locale.localeId;
          break;
        }
      }
      final internetAvailable = await _hasInternet();
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          localeId: portugueseLocale,
          onDevice: !internetAvailable,
        ),
        onResult: (result) {
          if (!mounted) return;
          setState(() {
            _messageController.text = result.recognizedWords;
            _messageController.selection = TextSelection.collapsed(
              offset: _messageController.text.length,
            );
          });
        },
      );
      if (mounted) setState(() => _state = AssistantState.listening);
    } catch (error) {
      if (mounted) {
        setState(() => _state = AssistantState.idle);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível iniciar o microfone: $error')),
        );
      }
    }
  }

  String get _latestAssistantText {
    for (final message in _messages.reversed) {
      if (message.role == 'assistant') return message.content;
    }
    return '';
  }

  Future<void> _toggleSpeechOutput() async {
    if (_ttsSpeaking) {
      await _tts.stop();
      if (mounted) setState(() => _ttsSpeaking = false);
      return;
    }
    final text = _latestAssistantText;
    if (text.isEmpty) return;
    try {
      // Android TTS engines can use a downloaded offline voice or a network voice.
      // Let the installed system engine decide; do not require Internet here.
      await _tts.setLanguage('pt-PT');
      await _tts.setSpeechRate(0.48);
      if (mounted) setState(() => _ttsSpeaking = true);
      await _tts.speak(text);
    } catch (error) {
      if (mounted) {
        setState(() => _ttsSpeaking = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Síntese de voz indisponível: $error')),
        );
      }
    }
  }

  Future<void> _clearMemory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Apagar memória local?'),
        content: const Text(
          'Isto apaga o histórico de conversas guardado neste telefone. '
          'A ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Apagar histórico'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _memory.clear();
    if (mounted) setState(() => _messages = []);
  }

  Future<void> _configureCloudToken() async {
    final controller = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Acesso ao cérebro na nuvem'),
        content: TextField(
          controller: controller,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(
            labelText: 'Token PODOLSKY',
            hintText: 'Cola o token criado no Cloudflare',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Guardar com segurança'),
          ),
        ],
      ),
    );
    if (saved == true) {
      try {
        await _cloudService.saveToken(controller.text);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Token guardado no armazenamento protegido do Android.')),
          );
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Não foi possível guardar o token: $error')),
          );
        }
      }
    }
    controller.dispose();
  }

  void _showSettings() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF101827),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'PODOLSKY',
                style: TextStyle(letterSpacing: 2, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 14),
              Text(_modelStatus, style: const TextStyle(color: Color(0xFFB7C8DA))),
              const SizedBox(height: 14),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.cloud_outlined),
                title: const Text('Configurar cérebro na nuvem'),
                subtitle: const Text('Guardar token de acesso protegido no Android'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _configureCloudToken();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.delete_outline),
                title: const Text('Apagar memória local'),
                subtitle: const Text('Remove o histórico guardado neste telefone'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _clearMemory();
                },
              ),
              const Text(
                'A PODOLSKY usa o cérebro na nuvem. As mensagens são enviadas ao Cloudflare AI. '
                'O reconhecimento de voz usa o serviço do Android e pode enviar áudio '
                'para reconhecimento online, consumindo dados móveis. A síntese de voz '
                'depende da voz instalada e pode funcionar offline ou online.',
                style: TextStyle(fontSize: 12, color: Color(0xFF8292A8)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _messageBubble(ConversationMessage message) {
    final isUser = message.role == 'user';
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.88,
        ),
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isUser ? const Color(0xFF1B3450) : const Color(0xFF111B2A),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0x334F7799)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              message.content,
              style: const TextStyle(height: 1.5, fontSize: 16),
            ),
            if (message.sources.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text(
                'Fontes',
                style: TextStyle(
                  color: Color(0xFF8BE9FF),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              for (final source in message.sources)
                TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    alignment: Alignment.centerLeft,
                  ),
                  onPressed: () => launchUrl(
                    source,
                    mode: LaunchMode.externalApplication,
                  ),
                  child: Text(
                    source.host,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.12),
                      radius: 0.9,
                      colors: [
                        const Color(0xFF14263D).withValues(alpha: 0.55),
                        const Color(0xFF070A12),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 16, 0),
                  child: Row(
                    children: [
                      const Text(
                        'PODOLSKY',
                        style: TextStyle(
                          letterSpacing: 4,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Ouvir última resposta',
                        onPressed: _messages.any((m) => m.role == 'assistant')
                            ? _toggleSpeechOutput
                            : null,
                        icon: Icon(
                          _ttsSpeaking ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Definições',
                        onPressed: _showSettings,
                        icon: const Icon(Icons.tune_rounded),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: 290,
                  height: 290,
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) => CustomPaint(
                      painter: WavePainter(
                        progress: _controller.value,
                        state: _state,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Text(
                    _statusText,
                    key: ValueKey(_statusText),
                    style: const TextStyle(
                      fontSize: 17,
                      letterSpacing: 1.2,
                      color: Color(0xFFDCEBFA),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'A tua assistente, num só lugar.',
                  style: TextStyle(color: Color(0xFF8292A8), fontSize: 13),
                ),
                if (_messages.isNotEmpty)
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) =>
                          _messageBubble(_messages[index]),
                    ),
                  )
                else
                  const Spacer(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
                  child: Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: _speech.isListening ? 'Parar de ouvir' : 'Falar',
                        onPressed: _busy ? null : _toggleListening,
                        icon: Icon(
                          _speech.isListening
                              ? Icons.mic_rounded
                              : Icons.mic_none_rounded,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _messageController,
                          textInputAction: TextInputAction.send,
                          minLines: 1,
                          maxLines: 4,
                          onSubmitted: (_) => _sendText(),
                          decoration: InputDecoration(
                            hintText: 'Escreve ou fala uma mensagem…',
                            filled: true,
                            fillColor: const Color(0xFF111B2A),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 14,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(28),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Enviar',
                        onPressed: _busy ? null : _sendText,
                        icon: const Icon(Icons.arrow_upward_rounded),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class WavePainter extends CustomPainter {
  WavePainter({required this.progress, required this.state});

  final double progress;
  final AssistantState state;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final intensity = switch (state) {
      AssistantState.idle => 0.55,
      AssistantState.listening => 1.0,
      AssistantState.thinking => 0.78,
      AssistantState.speaking => 0.92,
    };

    for (var ring = 0; ring < 7; ring++) {
      final phase = (progress * 2 * 3.141592653589793) + ring * 0.72;
      final base = 42.0 + ring * 13.0;
      final pulse = (1 + _sin(phase)) * 7 * intensity;
      final radius = base + pulse;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ring == 0 ? 2.2 : 1.15
        ..color = Color.lerp(
          const Color(0xFF73E5FF),
          const Color(0xFFB49AFF),
          ring / 6,
        )!.withValues(alpha: (0.34 - ring * 0.035) * intensity);
      canvas.drawCircle(center, radius, paint);
    }

    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF8BE9FF).withValues(alpha: 0.28 * intensity),
          const Color(0xFF8BE9FF).withValues(alpha: 0.02),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: 78));
    canvas.drawCircle(center, 78, glow);

    final core = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xFFB7F4FF), Color(0xFF5A9EC4), Color(0xFF263B67)],
      ).createShader(Rect.fromCircle(center: center, radius: 19));
    canvas.drawCircle(center, 17 + 2 * intensity * _sin(progress * 6.28), core);
  }

  double _sin(double value) {
    final x = value % (2 * 3.141592653589793);
    final y = x > 3.141592653589793 ? x - 2 * 3.141592653589793 : x;
    final y2 = y * y;
    return y * (1 - y2 / 6 + y2 * y2 / 120);
  }

  @override
  bool shouldRepaint(covariant WavePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.state != state;
}
,
      caseSensitive: false,
    ).firstMatch(message.trim());
    if (domainCommand != null || dnsCommand != null || ipCommand != null) {
      try {
        final result = ipCommand != null
            ? await _osintService.lookupIp(ipCommand.group(1)!)
            : await _osintService.lookupDomain(
                (domainCommand ?? dnsCommand)!.group(1)!,
              );
        await _saveMessage(
          ConversationMessage(
            role: 'assistant',
            content: result.text,
            createdAt: DateTime.now(),
            sources: result.sources,
          ),
        );
      } catch (error) {
        await _saveMessage(
          ConversationMessage(
            role: 'assistant',
            content: 'A consulta OSINT não foi concluída: $error',
            createdAt: DateTime.now(),
          ),
        );
      }
      if (mounted) {
        setState(() {
          _busy = false;
          _state = AssistantState.idle;
        });
      }
      return;
    }

    final proposal = _agent.propose(message);
    if (proposal != null) {
      try {
        final confirmed = await _confirmAction(proposal);
        if (confirmed) {
          final needsInternet = proposal.type == AndroidActionType.maps ||
              proposal.type == AndroidActionType.website;
          final internetAvailable = !needsInternet || await _hasInternet();
          final opened = internetAvailable
              ? await _agent.execute(proposal)
              : false;
          await _saveMessage(
            ConversationMessage(
              role: 'assistant',
              content: !internetAvailable
                  ? 'Ação bloqueada: não existe ligação à Internet. Liga o Wi-Fi ou os dados móveis.'
                  : opened
                      ? 'Ação autorizada: ${proposal.description}.'
                      : 'O Android não conseguiu abrir a aplicação solicitada.',
              createdAt: DateTime.now(),
            ),
          );
        } else {
          await _saveMessage(
            ConversationMessage(
              role: 'assistant',
              content: 'Ação cancelada. Não foi executada nenhuma operação.',
              createdAt: DateTime.now(),
            ),
          );
        }
      } catch (error) {
        await _saveMessage(
          ConversationMessage(
            role: 'assistant',
            content: 'Não foi possível executar a ação: $error',
            createdAt: DateTime.now(),
          ),
        );
      }
      if (mounted) {
        setState(() {
          _busy = false;
          _state = AssistantState.idle;
        });
      }
      return;
    }

    try {
      final reply = await _engine.respond(
        AssistantRequest(
          text: message,
          allowWebSearch: true,
          history: recentContext
              .map(
                (item) => AssistantContextMessage(
                  role: item.role,
                  content: item.content,
                ),
              )
              .toList(growable: false),
        ),
      );
      final assistantMessage = ConversationMessage(
        role: 'assistant',
        content: reply.text,
        createdAt: DateTime.now(),
        sources: reply.sources,
      );
      await _saveMessage(assistantMessage);
      if (!mounted) return;
      setState(() {
        _state = AssistantState.speaking;
        _busy = false;
      });
      if (reply.usedFallback) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'A pesquisa online não ficou disponível; foi usada a resposta local.',
            ),
          ),
        );
      }
    } catch (error) {
      final messageText = error.toString().contains('ligação à Internet')
          ? 'Não existe ligação à Internet. Liga o Wi-Fi ou os dados móveis e tenta novamente.'
          : 'Não consegui obter resposta do cérebro na nuvem. Verifica o token, '
              'a ligação à Internet e a quota gratuita. Não existe fallback pago.\n\n'
              'Detalhe: $error';
      await _saveMessage(
        ConversationMessage(
          role: 'assistant',
          content: messageText,
          createdAt: DateTime.now(),
        ),
      );
      if (!mounted) return;
      setState(() {
        _state = AssistantState.idle;
        _busy = false;
      });
    }
  }

  Future<void> _toggleListening() async {
    if (_speech.isListening) {
      await _speech.stop();
      if (mounted) setState(() => _state = AssistantState.idle);
      return;
    }

    try {
      // Android may use an installed offline recognizer or a network service.
      // Do not block microphone use merely because the device is offline.
      if (!_speechReady) {
        _speechReady = await _speech.initialize(
          onStatus: (status) {
            if (!mounted) return;
            setState(() {
              _state = status == 'listening'
                  ? AssistantState.listening
                  : AssistantState.idle;
            });
          },
          onError: (error) {
            if (!mounted) return;
            setState(() => _state = AssistantState.idle);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(content: Text('Reconhecimento de voz: ${error.errorMsg}')),
            );
          },
        );
      }
      if (!_speechReady) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('O reconhecimento de voz não está disponível neste aparelho.'),
            ),
          );
        }
        return;
      }
      String? portugueseLocale;
      for (final locale in await _speech.locales()) {
        if (locale.localeId.toLowerCase().startsWith('pt')) {
          portugueseLocale = locale.localeId;
          break;
        }
      }
      final internetAvailable = await _hasInternet();
      await _speech.listen(
        listenOptions: stt.SpeechListenOptions(
          localeId: portugueseLocale,
          onDevice: !internetAvailable,
        ),
        onResult: (result) {
          if (!mounted) return;
          setState(() {
            _messageController.text = result.recognizedWords;
            _messageController.selection = TextSelection.collapsed(
              offset: _messageController.text.length,
            );
          });
        },
      );
      if (mounted) setState(() => _state = AssistantState.listening);
    } catch (error) {
      if (mounted) {
        setState(() => _state = AssistantState.idle);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível iniciar o microfone: $error')),
        );
      }
    }
  }

  String get _latestAssistantText {
    for (final message in _messages.reversed) {
      if (message.role == 'assistant') return message.content;
    }
    return '';
  }

  Future<void> _toggleSpeechOutput() async {
    if (_ttsSpeaking) {
      await _tts.stop();
      if (mounted) setState(() => _ttsSpeaking = false);
      return;
    }
    final text = _latestAssistantText;
    if (text.isEmpty) return;
    try {
      // Android TTS engines can use a downloaded offline voice or a network voice.
      // Let the installed system engine decide; do not require Internet here.
      await _tts.setLanguage('pt-PT');
      await _tts.setSpeechRate(0.48);
      if (mounted) setState(() => _ttsSpeaking = true);
      await _tts.speak(text);
    } catch (error) {
      if (mounted) {
        setState(() => _ttsSpeaking = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Síntese de voz indisponível: $error')),
        );
      }
    }
  }

  Future<void> _clearMemory() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Apagar memória local?'),
        content: const Text(
          'Isto apaga o histórico de conversas guardado neste telefone. '
          'A ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Apagar histórico'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await _memory.clear();
    if (mounted) setState(() => _messages = []);
  }

  Future<void> _configureCloudToken() async {
    final controller = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Acesso ao cérebro na nuvem'),
        content: TextField(
          controller: controller,
          obscureText: true,
          autocorrect: false,
          enableSuggestions: false,
          decoration: const InputDecoration(
            labelText: 'Token PODOLSKY',
            hintText: 'Cola o token criado no Cloudflare',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Guardar com segurança'),
          ),
        ],
      ),
    );
    if (saved == true) {
      try {
        await _cloudService.saveToken(controller.text);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Token guardado no armazenamento protegido do Android.')),
          );
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Não foi possível guardar o token: $error')),
          );
        }
      }
    }
    controller.dispose();
  }

  void _showSettings() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: const Color(0xFF101827),
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text(
                'PODOLSKY',
                style: TextStyle(letterSpacing: 2, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 14),
              Text(_modelStatus, style: const TextStyle(color: Color(0xFFB7C8DA))),
              const SizedBox(height: 14),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.cloud_outlined),
                title: const Text('Configurar cérebro na nuvem'),
                subtitle: const Text('Guardar token de acesso protegido no Android'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _configureCloudToken();
                },
              ),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.delete_outline),
                title: const Text('Apagar memória local'),
                subtitle: const Text('Remove o histórico guardado neste telefone'),
                onTap: () {
                  Navigator.pop(sheetContext);
                  _clearMemory();
                },
              ),
              const Text(
                'A PODOLSKY usa o cérebro na nuvem. As mensagens são enviadas ao Cloudflare AI. '
                'O reconhecimento de voz usa o serviço do Android e pode enviar áudio '
                'para reconhecimento online, consumindo dados móveis. A síntese de voz '
                'depende da voz instalada e pode funcionar offline ou online.',
                style: TextStyle(fontSize: 12, color: Color(0xFF8292A8)),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _messageBubble(ConversationMessage message) {
    final isUser = message.role == 'user';
    return Align(
      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        constraints: BoxConstraints(
          maxWidth: MediaQuery.sizeOf(context).width * 0.88,
        ),
        margin: const EdgeInsets.symmetric(vertical: 6),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: isUser ? const Color(0xFF1B3450) : const Color(0xFF111B2A),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0x334F7799)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SelectableText(
              message.content,
              style: const TextStyle(height: 1.5, fontSize: 16),
            ),
            if (message.sources.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text(
                'Fontes',
                style: TextStyle(
                  color: Color(0xFF8BE9FF),
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
              for (final source in message.sources)
                TextButton(
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.zero,
                    alignment: Alignment.centerLeft,
                  ),
                  onPressed: () => launchUrl(
                    source,
                    mode: LaunchMode.externalApplication,
                  ),
                  child: Text(
                    source.host,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: Stack(
          children: [
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(0, -0.12),
                      radius: 0.9,
                      colors: [
                        const Color(0xFF14263D).withValues(alpha: 0.55),
                        const Color(0xFF070A12),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(24, 18, 16, 0),
                  child: Row(
                    children: [
                      const Text(
                        'PODOLSKY',
                        style: TextStyle(
                          letterSpacing: 4,
                          fontSize: 14,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const Spacer(),
                      IconButton(
                        tooltip: 'Ouvir última resposta',
                        onPressed: _messages.any((m) => m.role == 'assistant')
                            ? _toggleSpeechOutput
                            : null,
                        icon: Icon(
                          _ttsSpeaking ? Icons.volume_off_rounded : Icons.volume_up_rounded,
                        ),
                      ),
                      IconButton(
                        tooltip: 'Definições',
                        onPressed: _showSettings,
                        icon: const Icon(Icons.tune_rounded),
                      ),
                    ],
                  ),
                ),
                const Spacer(),
                SizedBox(
                  width: 290,
                  height: 290,
                  child: AnimatedBuilder(
                    animation: _controller,
                    builder: (context, child) => CustomPaint(
                      painter: WavePainter(
                        progress: _controller.value,
                        state: _state,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 24),
                AnimatedSwitcher(
                  duration: const Duration(milliseconds: 250),
                  child: Text(
                    _statusText,
                    key: ValueKey(_statusText),
                    style: const TextStyle(
                      fontSize: 17,
                      letterSpacing: 1.2,
                      color: Color(0xFFDCEBFA),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                const Text(
                  'A tua assistente, num só lugar.',
                  style: TextStyle(color: Color(0xFF8292A8), fontSize: 13),
                ),
                if (_messages.isNotEmpty)
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.fromLTRB(18, 14, 18, 10),
                      itemCount: _messages.length,
                      itemBuilder: (context, index) =>
                          _messageBubble(_messages[index]),
                    ),
                  )
                else
                  const Spacer(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
                  child: Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: _speech.isListening ? 'Parar de ouvir' : 'Falar',
                        onPressed: _busy ? null : _toggleListening,
                        icon: Icon(
                          _speech.isListening
                              ? Icons.mic_rounded
                              : Icons.mic_none_rounded,
                        ),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _messageController,
                          textInputAction: TextInputAction.send,
                          minLines: 1,
                          maxLines: 4,
                          onSubmitted: (_) => _sendText(),
                          decoration: InputDecoration(
                            hintText: 'Escreve ou fala uma mensagem…',
                            filled: true,
                            fillColor: const Color(0xFF111B2A),
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 18,
                              vertical: 14,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(28),
                              borderSide: BorderSide.none,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 8),
                      IconButton(
                        tooltip: 'Enviar',
                        onPressed: _busy ? null : _sendText,
                        icon: const Icon(Icons.arrow_upward_rounded),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class WavePainter extends CustomPainter {
  WavePainter({required this.progress, required this.state});

  final double progress;
  final AssistantState state;

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final intensity = switch (state) {
      AssistantState.idle => 0.55,
      AssistantState.listening => 1.0,
      AssistantState.thinking => 0.78,
      AssistantState.speaking => 0.92,
    };

    for (var ring = 0; ring < 7; ring++) {
      final phase = (progress * 2 * 3.141592653589793) + ring * 0.72;
      final base = 42.0 + ring * 13.0;
      final pulse = (1 + _sin(phase)) * 7 * intensity;
      final radius = base + pulse;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = ring == 0 ? 2.2 : 1.15
        ..color = Color.lerp(
          const Color(0xFF73E5FF),
          const Color(0xFFB49AFF),
          ring / 6,
        )!.withValues(alpha: (0.34 - ring * 0.035) * intensity);
      canvas.drawCircle(center, radius, paint);
    }

    final glow = Paint()
      ..shader = RadialGradient(
        colors: [
          const Color(0xFF8BE9FF).withValues(alpha: 0.28 * intensity),
          const Color(0xFF8BE9FF).withValues(alpha: 0.02),
          Colors.transparent,
        ],
      ).createShader(Rect.fromCircle(center: center, radius: 78));
    canvas.drawCircle(center, 78, glow);

    final core = Paint()
      ..shader = const RadialGradient(
        colors: [Color(0xFFB7F4FF), Color(0xFF5A9EC4), Color(0xFF263B67)],
      ).createShader(Rect.fromCircle(center: center, radius: 19));
    canvas.drawCircle(center, 17 + 2 * intensity * _sin(progress * 6.28), core);
  }

  double _sin(double value) {
    final x = value % (2 * 3.141592653589793);
    final y = x > 3.141592653589793 ? x - 2 * 3.141592653589793 : x;
    final y2 = y * y;
    return y * (1 - y2 / 6 + y2 * y2 / 120);
  }

  @override
  bool shouldRepaint(covariant WavePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.state != state;
}
