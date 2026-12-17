import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:url_launcher/url_launcher.dart';

import 'core/memory/conversation_store.dart';
import 'core/osint/osint_investigation_service.dart';
import 'core/web/duckduckgo_search_service.dart';
import 'features/osint/osint_workspace_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const PodolskyApp());
}

class PodolskyApp extends StatelessWidget {
  const PodolskyApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'PODOLSKY OSINT',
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
    home: const OsintHomePage(),
  );
}

class OsintHomePage extends StatefulWidget {
  const OsintHomePage({super.key, this.initializeDeviceServices = true});
  final bool initializeDeviceServices;

  @override
  State<OsintHomePage> createState() => _OsintHomePageState();
}

class _OsintHomePageState extends State<OsintHomePage> {
  final _controller = TextEditingController();
  final _history = ConversationStore();
  final _speech = stt.SpeechToText();
  late final DuckDuckGoSearchService _web;
  late final OsintInvestigationService _osint;
  List<ConversationMessage> _messages = [];
  bool _busy = false;
  bool _speechReady = false;

  @override
  void initState() {
    super.initState();
    _web = DuckDuckGoSearchService();
    _osint = OsintInvestigationService(_web);
    if (widget.initializeDeviceServices) unawaited(_loadHistory());
  }

  Future<void> _loadHistory() async {
    try {
      final messages = await _history.recent();
      if (mounted) setState(() => _messages = messages);
    } catch (_) {}
  }

  Future<void> _save(String role, String text, [List<Uri> sources = const []]) async {
    final message = ConversationMessage(role: role, content: text, createdAt: DateTime.now(), sources: sources);
    if (!widget.initializeDeviceServices) {
      if (mounted) setState(() => _messages = [..._messages, message]);
      return;
    }
    try {
      await _history.save(message);
    } catch (_) {}
    if (mounted) setState(() => _messages = [..._messages, message]);
  }

  String _buildCommand(String input) {
    final value = input.trim();
    if (value.toLowerCase().startsWith('osint ')) return value;
    if (InternetAddress.tryParse(value) != null) return 'OSINT IP: $value';
    final domain = RegExp(r'^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$', caseSensitive: false);
    if (domain.hasMatch(value)) return 'OSINT domínio: $value';
    if (RegExp(r'^@?[A-Za-z0-9._-]{1,64}$').hasMatch(value)) return 'OSINT utilizador: $value';
    return 'OSINT pesquisa: $value';
  }

  Future<void> _investigate() async {
    final input = _controller.text.trim();
    if (input.isEmpty || _busy) return;
    FocusScope.of(context).unfocus();
    _controller.clear();
    setState(() => _busy = true);
    await _save('user', input);
    try {
      final result = await _osint.investigate(_buildCommand(input));
      await _save('assistant', result.text, result.sources);
    } catch (error) {
      await _save('assistant', 'A investigação OSINT não foi concluída: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _toggleSpeech() async {
    if (_speech.isListening) {
      await _speech.stop();
      return;
    }
    try {
      if (!_speechReady) {
        _speechReady = await _speech.initialize(
          onError: (error) {
            if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Voz indisponível: ${error.errorMsg}')));
          },
        );
      }
      if (!_speechReady) return;
      final locales = await _speech.locales();
      String? localeId;
      for (final locale in locales) {
        if (locale.localeId.toLowerCase().startsWith('pt')) { localeId = locale.localeId; break; }
      }
      await _speech.listen(
        localeId: localeId,
        onResult: (result) {
          if (mounted) setState(() => _controller.text = result.recognizedWords);
        },
      );
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível iniciar a voz: $error')));
    }
  }

  Future<void> _clearHistory() async {
    await _history.clear();
    if (mounted) setState(() => _messages = []);
  }

  @override
  void dispose() {
    _controller.dispose();
    _web.dispose();
    _osint.dispose();
    if (widget.initializeDeviceServices) {
      unawaited(_speech.stop());
      unawaited(_history.close());
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('PODOLSKY · OSINT', style: TextStyle(letterSpacing: 1.5, fontWeight: FontWeight.w700)),
      actions: [
        IconButton(
          tooltip: 'Ferramentas OSINT',
          icon: const Icon(Icons.travel_explore_rounded),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const OsintWorkspacePage())),
        ),
        PopupMenuButton<String>(
          onSelected: (value) { if (value == 'clear') _clearHistory(); },
          itemBuilder: (_) => const [PopupMenuItem(value: 'clear', child: Text('Apagar histórico'))],
        ),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          const Padding(
            padding: EdgeInsets.fromLTRB(20, 14, 20, 10),
            child: Column(
              children: [
                Text('CENTRO DE INVESTIGAÇÃO DIGITAL', textAlign: TextAlign.center, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700, letterSpacing: 1)),
                SizedBox(height: 6),
                Text('Pesquisa em fontes públicas: utilizadores, domínios, IPs e termos de investigação.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF9EADC0), height: 1.4)),
              ],
            ),
          ),
          Expanded(
            child: _messages.isEmpty
              ? const Center(child: Padding(padding: EdgeInsets.all(28), child: Text('Escreve um IP, domínio, nome de utilizador ou assunto para iniciar uma investigação OSINT.', textAlign: TextAlign.center, style: TextStyle(color: Color(0xFF8292A8), fontSize: 15, height: 1.5))))
              : ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 16),
                  itemCount: _messages.length,
                  itemBuilder: (context, index) {
                    final message = _messages[index];
                    final isUser = message.role == 'user';
                    return Align(
                      alignment: isUser ? Alignment.centerRight : Alignment.centerLeft,
                      child: Container(
                        width: double.infinity,
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: isUser ? const Color(0xFF163044) : const Color(0xFF101827),
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: const Color(0xFF26384C)),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(isUser ? 'PESQUISA' : 'RELATÓRIO OSINT', style: const TextStyle(color: Color(0xFF8BE9FF), fontSize: 11, fontWeight: FontWeight.bold, letterSpacing: 1)),
                            const SizedBox(height: 8),
                            SelectableText(message.content, style: const TextStyle(height: 1.45, fontSize: 14)),
                            for (final source in message.sources)
                              TextButton.icon(
                                onPressed: () => launchUrl(source, mode: LaunchMode.externalApplication),
                                icon: const Icon(Icons.open_in_new, size: 15),
                                label: Text(source.host, overflow: TextOverflow.ellipsis),
                              ),
                          ],
                        ),
                      ),
                    );
                  },
                ),
          ),
          if (_busy) const LinearProgressIndicator(minHeight: 2),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 16),
            child: Row(
              children: [
                IconButton.filledTonal(onPressed: _busy ? null : _toggleSpeech, icon: Icon(_speech.isListening ? Icons.mic : Icons.mic_none), tooltip: 'Ditado por voz'),
                const SizedBox(width: 8),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    minLines: 1,
                    maxLines: 4,
                    textInputAction: TextInputAction.send,
                    onSubmitted: (_) => _investigate(),
                    decoration: InputDecoration(
                      hintText: 'Pesquisar em fontes públicas…',
                      filled: true,
                      fillColor: const Color(0xFF111B2A),
                      contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      border: OutlineInputBorder(borderRadius: BorderRadius.circular(24), borderSide: BorderSide.none),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filled(onPressed: _busy ? null : _investigate, icon: const Icon(Icons.search), tooltip: 'Investigar'),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
