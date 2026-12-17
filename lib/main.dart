import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:url_launcher/url_launcher.dart';

import 'core/memory/conversation_store.dart';
import 'core/osint/osint_investigation_service.dart';
import 'core/web/duckduckgo_search_service.dart';
import 'features/osint/osint_workspace_page.dart';
import 'features/browser/form_assist_page.dart';

const _background = Color(0xFF080B10);
const _panel = Color(0xFF111821);
const _panelSoft = Color(0xFF17222E);
const _line = Color(0xFF263442);
const _muted = Color(0xFF91A0AE);
const _accent = Color(0xFFB8F36B);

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
      scaffoldBackgroundColor: _background,
      colorScheme: const ColorScheme.dark(
        primary: _accent,
        secondary: Color(0xFF79C8D8),
        surface: _panel,
      ),
      appBarTheme: const AppBarTheme(
        backgroundColor: _background,
        foregroundColor: Colors.white,
        elevation: 0,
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
  String _selectedType = 'auto';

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
    final type = _selectedType;
    if (type == 'ip') return 'OSINT IP: $value';
    if (type == 'domain') return 'OSINT domínio: $value';
    if (type == 'user') return 'OSINT utilizador: $value';
    if (type == 'search') return 'OSINT pesquisa: $value';
    if (InternetAddress.tryParse(value) != null) return 'OSINT IP: $value';
    final domain = RegExp(r'^(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\\.)+[a-z]{2,63}$', caseSensitive: false);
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
      if (mounted) setState(() {});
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
      if (mounted) setState(() {});
    } catch (error) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('Não foi possível iniciar a voz: $error')));
    }
  }

  Future<void> _clearHistory() async {
    await _history.clear();
    if (mounted) setState(() => _messages = []);
  }

  String _hintForType() => switch (_selectedType) {
    'ip' => 'Ex.: 8.8.8.8',
    'domain' => 'Ex.: exemplo.ao',
    'user' => 'Ex.: @nome_de_utilizador',
    'search' => 'Escreve um termo ou assunto público',
    _ => 'IP, domínio, utilizador ou termo de pesquisa',
  };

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

  Widget _typeOption(String value, String label, IconData icon) {
    final selected = _selectedType == value;
    return Expanded(
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: _busy ? null : () => setState(() => _selectedType = value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 4),
          decoration: BoxDecoration(
            color: selected ? _accent.withValues(alpha: 0.12) : _panel,
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: selected ? _accent : _line),
          ),
          child: Column(
            children: [
              Icon(icon, size: 19, color: selected ? _accent : _muted),
              const SizedBox(height: 5),
              Text(label, maxLines: 1, style: TextStyle(fontSize: 11, fontWeight: selected ? FontWeight.w700 : FontWeight.w500, color: selected ? _accent : _muted)),
            ],
          ),
        ),
      ),
    );
  }

  Widget _messageCard(ConversationMessage message, int index) {
    final isQuery = message.role == 'user';
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _panel,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: _line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 29,
                height: 29,
                decoration: BoxDecoration(
                  color: isQuery ? const Color(0xFF253849) : _accent.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(isQuery ? Icons.manage_search : Icons.fact_check_outlined, size: 17, color: isQuery ? const Color(0xFF9ED9E5) : _accent),
              ),
              const SizedBox(width: 9),
              Expanded(
                child: Text(isQuery ? 'CONSULTA' : 'RESULTADO DA INVESTIGAÇÃO', style: const TextStyle(fontSize: 10, letterSpacing: 1.1, fontWeight: FontWeight.w800, color: _muted)),
              ),
              Text('${index + 1}'.padLeft(2, '0'), style: const TextStyle(fontSize: 11, color: Color(0xFF637382))),
            ],
          ),
          const SizedBox(height: 12),
          SelectableText(message.content, style: const TextStyle(fontSize: 14, height: 1.55, color: Color(0xFFE1E8ED))),
          if (message.sources.isNotEmpty) ...[
            const SizedBox(height: 13),
            const Divider(color: _line, height: 1),
            const SizedBox(height: 8),
            const Text('FONTES PÚBLICAS', style: TextStyle(fontSize: 9, letterSpacing: 1.2, color: _muted, fontWeight: FontWeight.bold)),
            const SizedBox(height: 4),
            for (final source in message.sources)
              InkWell(
                onTap: () => launchUrl(source, mode: LaunchMode.externalApplication),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      const Icon(Icons.open_in_new, size: 14, color: _accent),
                      const SizedBox(width: 8),
                      Expanded(child: Text(source.host, style: const TextStyle(fontSize: 12, color: _accent), overflow: TextOverflow.ellipsis)),
                      const Icon(Icons.chevron_right, size: 16, color: _muted),
                    ],
                  ),
                ),
              ),
          ],
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      toolbarHeight: 66,
      titleSpacing: 18,
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(color: _accent, borderRadius: BorderRadius.circular(9)),
            child: const Icon(Icons.radar, color: Color(0xFF10170A), size: 23),
          ),
          const SizedBox(width: 11),
          const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('PODOLSKY', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w900, letterSpacing: 1.8)),
              Text('OPEN-SOURCE INTELLIGENCE', style: TextStyle(fontSize: 8, color: _muted, letterSpacing: 1.05, fontWeight: FontWeight.w700)),
            ],
          ),
        ],
      ),
      actions: [
        IconButton(
          tooltip: 'Assistente de formulários',
          icon: const Icon(Icons.assignment_outlined, color: _muted),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const FormAssistPage())),
        ),
        IconButton(
          tooltip: 'Módulos OSINT',
          icon: const Icon(Icons.grid_view_rounded, color: _muted),
          onPressed: () => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const OsintWorkspacePage())),
        ),
        PopupMenuButton<String>(
          icon: const Icon(Icons.more_vert, color: _muted),
          onSelected: (value) { if (value == 'clear') _clearHistory(); },
          itemBuilder: (_) => const [PopupMenuItem(value: 'clear', child: Text('Limpar registo'))],
        ),
        const SizedBox(width: 5),
      ],
    ),
    body: SafeArea(
      child: Column(
        children: [
          Expanded(
            child: ListView(
              padding: const EdgeInsets.fromLTRB(17, 12, 17, 14),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: const Color(0xFF121B24),
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: _line),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          const Expanded(child: Text('PAINEL DE INVESTIGAÇÃO', style: TextStyle(fontSize: 10, color: _muted, letterSpacing: 1.4, fontWeight: FontWeight.w800))),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
                            decoration: BoxDecoration(color: const Color(0xFF1D3020), borderRadius: BorderRadius.circular(5)),
                            child: const Row(children: [Icon(Icons.circle, size: 6, color: _accent), SizedBox(width: 6), Text('OSINT ATIVO', style: TextStyle(fontSize: 9, color: _accent, fontWeight: FontWeight.w800, letterSpacing: .6))]),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      const Text('Investigar. Verificar. Documentar.', style: TextStyle(fontSize: 21, fontWeight: FontWeight.w800, letterSpacing: -.4)),
                      const SizedBox(height: 5),
                      const Text('Recolha e análise de informação disponível em fontes públicas.', style: TextStyle(color: _muted, fontSize: 12, height: 1.4)),
                    ],
                  ),
                ),
                const SizedBox(height: 19),
                const Text('TIPO DE INVESTIGAÇÃO', style: TextStyle(fontSize: 10, color: _muted, letterSpacing: 1.3, fontWeight: FontWeight.w800)),
                const SizedBox(height: 9),
                Row(
                  children: [
                    _typeOption('auto', 'Automático', Icons.auto_awesome),
                    const SizedBox(width: 7),
                    _typeOption('user', 'Utilizador', Icons.alternate_email),
                    const SizedBox(width: 7),
                    _typeOption('domain', 'Domínio', Icons.language),
                    const SizedBox(width: 7),
                    _typeOption('ip', 'Endereço IP', Icons.hub_outlined),
                  ],
                ),
                const SizedBox(height: 18),
                Row(
                  children: [
                    const Expanded(child: Text('REGISTO DE INVESTIGAÇÕES', style: TextStyle(fontSize: 10, color: _muted, letterSpacing: 1.3, fontWeight: FontWeight.w800))),
                    if (_messages.isNotEmpty)
                      Text('${_messages.where((m) => m.role == 'assistant').length} RESULTADOS', style: const TextStyle(fontSize: 9, color: _accent, fontWeight: FontWeight.w800, letterSpacing: .6)),
                  ],
                ),
                const SizedBox(height: 10),
                if (_messages.isEmpty)
                  Container(
                    padding: const EdgeInsets.symmetric(vertical: 28, horizontal: 18),
                    decoration: BoxDecoration(color: _panel, borderRadius: BorderRadius.circular(13), border: Border.all(color: _line)),
                    child: const Column(
                      children: [
                        Icon(Icons.folder_open_outlined, size: 30, color: Color(0xFF667887)),
                        SizedBox(height: 10),
                        Text('Nenhuma investigação iniciada', style: TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                        SizedBox(height: 5),
                        Text('Escolhe um tipo de pesquisa e introduz um alvo ou termo no campo abaixo.', textAlign: TextAlign.center, style: TextStyle(color: _muted, fontSize: 12, height: 1.5)),
                      ],
                    ),
                  )
                else
                  for (var i = 0; i < _messages.length; i++) _messageCard(_messages[i], i),
              ],
            ),
          ),
          if (_busy) const LinearProgressIndicator(minHeight: 2, color: _accent, backgroundColor: _panel),
          Container(
            padding: const EdgeInsets.fromLTRB(15, 12, 15, 14),
            decoration: const BoxDecoration(
              color: Color(0xFF0D131B),
              border: Border(top: BorderSide(color: _line)),
            ),
            child: Row(
              children: [
                IconButton(
                  onPressed: _busy ? null : _toggleSpeech,
                  style: IconButton.styleFrom(
                    backgroundColor: _panelSoft,
                    foregroundColor: _speech.isListening ? _accent : _muted,
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                  ),
                  icon: Icon(_speech.isListening ? Icons.mic : Icons.mic_none),
                  tooltip: 'Ditado por voz',
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: TextField(
                    controller: _controller,
                    minLines: 1,
                    maxLines: 3,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _investigate(),
                    decoration: InputDecoration(
                      hintText: _hintForType(),
                      hintStyle: const TextStyle(color: Color(0xFF72818F), fontSize: 13),
                      filled: true,
                      fillColor: _panel,
                      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
                      enabledBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _line)),
                      focusedBorder: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: const BorderSide(color: _accent)),
                    ),
                  ),
                ),
                const SizedBox(width: 9),
                SizedBox(
                  height: 48,
                  width: 48,
                  child: FilledButton(
                    onPressed: _busy ? null : _investigate,
                    style: FilledButton.styleFrom(
                      backgroundColor: _accent,
                      foregroundColor: const Color(0xFF11170B),
                      padding: EdgeInsets.zero,
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
                    ),
                    child: _busy ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Color(0xFF11170B))) : const Icon(Icons.arrow_upward_rounded),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
