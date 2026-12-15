import 'package:flutter/material.dart';

import 'core/ai/local_llama_service.dart';
import 'core/ai/local_model_info.dart';
import 'core/ai/local_model_installer.dart';
import 'core/assistant/assistant_engine.dart';
import 'core/assistant/assistant_request.dart';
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
  const AssistantHomePage({super.key});

  @override
  State<AssistantHomePage> createState() => _AssistantHomePageState();
}

class _AssistantHomePageState extends State<AssistantHomePage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final LocalModelInstaller _installer;
  late final LocalLlamaService _localService;
  late final DuckDuckGoSearchService _webService;
  late final AssistantEngine _engine;

  AssistantState _state = AssistantState.idle;
  final TextEditingController _messageController = TextEditingController();
  String _reply = '';
  String _modelStatus = 'A verificar modelo local…';
  bool _modelReady = false;
  bool _busy = false;
  double? _downloadProgress;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
    _installer = LocalModelInstaller();
    _localService = LocalLlamaService();
    _webService = DuckDuckGoSearchService();
    _engine = AssistantEngine(
      router: AssistantRequestRouter(),
      localService: _localService,
      webService: _webService,
    );
    _checkLocalModel();
  }

  Future<void> _checkLocalModel() async {
    try {
      final installed = await _installer.isInstalled();
      if (!installed) {
        if (mounted) {
          setState(() => _modelStatus = 'Modelo local não instalado');
        }
        return;
      }
      await _localService.load((await _installer.modelFile()).path);
      if (mounted) {
        setState(() {
          _modelReady = true;
          _modelStatus = 'Modelo local pronto';
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() => _modelStatus = 'Falha ao carregar o modelo: $error');
      }
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    _messageController.dispose();
    _installer.dispose();
    _webService.dispose();
    _localService.unload();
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

  Future<void> _installModel() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Instalar cérebro local'),
        content: const Text(
          'O SmolLM2 360M Q2_K ocupa aproximadamente 219 MB. '
          'O download só começa depois desta confirmação. '
          'Para evitar gastar dados móveis, continua apenas quando '
          'estiveres ligado a uma rede Wi-Fi.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Estou em Wi-Fi — instalar'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    setState(() {
      _busy = true;
      _downloadProgress = 0;
      _modelStatus = 'A descarregar modelo…';
    });

    try {
      final file = await _installer.install(
        onProgress: (progress) {
          if (mounted) setState(() => _downloadProgress = progress);
        },
      );
      await _localService.load(file.path);
      if (!mounted) return;
      setState(() {
        _modelReady = true;
        _modelStatus = 'Modelo local pronto';
        _downloadProgress = null;
        _busy = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Modelo instalado e carregado.')),
      );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _modelStatus = 'Falha na instalação: $error';
        _downloadProgress = null;
        _busy = false;
      });
    }
  }

  Future<void> _sendText() async {
    final message = _messageController.text.trim();
    if (message.isEmpty || _busy) return;
    FocusScope.of(context).unfocus();
    _messageController.clear();

    setState(() {
      _busy = true;
      _state = AssistantState.thinking;
      _reply = '';
    });

    try {
      final reply = await _engine.respond(
        AssistantRequest(text: message, allowWebSearch: true),
      );
      if (!mounted) return;
      setState(() {
        _reply = reply.text;
        _state = AssistantState.speaking;
        _busy = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _reply = _modelReady
            ? 'Não consegui concluir a resposta. Verifica a ligação e tenta novamente.'
            : 'O modelo local ainda não está instalado. Para usar a pesquisa '
                'na Internet, começa a mensagem com “pesquisa na internet”. '
                'O resto das mensagens não é enviado online automaticamente. '
                '\n\nDetalhe: $error';
        _state = AssistantState.idle;
        _busy = false;
      });
    }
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
              if (_downloadProgress != null) ...[
                const SizedBox(height: 12),
                LinearProgressIndicator(value: _downloadProgress),
                const SizedBox(height: 4),
                Text('${(_downloadProgress! * 100).toStringAsFixed(0)}%'),
              ],
              const SizedBox(height: 14),
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.download_rounded),
                title: Text(_modelReady ? 'Modelo instalado' : 'Instalar modelo local'),
                subtitle: const Text('SmolLM2 360M Instruct · cerca de 219 MB'),
                enabled: !_busy && !_modelReady,
                onTap: () {
                  Navigator.pop(sheetContext);
                  _installModel();
                },
              ),
              const Text(
                'A pesquisa na Internet só é usada quando pedes pesquisa '
                'ou informação atualizada.',
                style: TextStyle(fontSize: 12, color: Color(0xFF8292A8)),
              ),
            ],
          ),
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
                if (_reply.isNotEmpty)
                  Expanded(
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.fromLTRB(22, 18, 22, 12),
                      child: Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(16),
                        decoration: BoxDecoration(
                          color: const Color(0xFF111B2A),
                          borderRadius: BorderRadius.circular(18),
                          border: Border.all(color: const Color(0x334F7799)),
                        ),
                        child: SelectableText(
                          _reply,
                          style: const TextStyle(height: 1.45, fontSize: 14),
                        ),
                      ),
                    ),
                  )
                else
                  const Spacer(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
                  child: Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Voz (em preparação)',
                        onPressed: null,
                        icon: const Icon(Icons.mic_none_rounded),
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: TextField(
                          controller: _messageController,
                          textInputAction: TextInputAction.send,
                          onSubmitted: (_) => _sendText(),
                          decoration: InputDecoration(
                            hintText: 'Escreve uma mensagem…',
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
