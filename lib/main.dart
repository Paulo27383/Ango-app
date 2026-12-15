import 'package:flutter/material.dart';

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
  AssistantState _state = AssistantState.idle;
  final TextEditingController _messageController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2400),
    )..repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    _messageController.dispose();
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

  void _cycleState() {
    setState(() {
      final next = (_state.index + 1) % AssistantState.values.length;
      _state = AssistantState.values[next];
    });
  }

  void _sendText() {
    final message = _messageController.text.trim();
    if (message.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _state = AssistantState.thinking;
      _messageController.clear();
    });
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(
        content: Text('O motor de conversa será ligado na próxima etapa.'),
        behavior: SnackBarBehavior.floating,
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
                  padding: const EdgeInsets.fromLTRB(24, 18, 24, 0),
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
                        onPressed: () {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text('Definições ainda em preparação.'),
                            ),
                          );
                        },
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
                const Spacer(),
                Padding(
                  padding: const EdgeInsets.fromLTRB(22, 0, 22, 24),
                  child: Row(
                    children: [
                      IconButton.filledTonal(
                        tooltip: 'Voz',
                        onPressed: _cycleState,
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
                        onPressed: _sendText,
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
    // Smooth periodic motion without an additional dependency.
    return _lookupSin(value);
  }

  double _lookupSin(double value) {
    // Polynomial approximation is sufficient for this decorative animation.
    final x = value % (2 * 3.141592653589793);
    final y = x > 3.141592653589793 ? x - 2 * 3.141592653589793 : x;
    final y2 = y * y;
    return y * (1 - y2 / 6 + y2 * y2 / 120);
  }

  @override
  bool shouldRepaint(covariant WavePainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.state != state;
}
