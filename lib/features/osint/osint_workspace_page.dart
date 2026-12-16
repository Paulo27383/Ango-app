import 'package:flutter/material.dart';

import '../../core/assistant/assistant_engine.dart';
import '../../core/osint/osint_investigation_service.dart';
import '../../core/web/duckduckgo_search_service.dart';

/// User-initiated public-source research. No private-profile scraping or
/// person identification is performed by this screen.
class OsintWorkspacePage extends StatefulWidget {
  const OsintWorkspacePage({super.key});

  @override
  State<OsintWorkspacePage> createState() => _OsintWorkspacePageState();
}

class _OsintWorkspacePageState extends State<OsintWorkspacePage> {
  final _subjectController = TextEditingController();
  late final DuckDuckGoSearchService _web;
  late final OsintInvestigationService _osint;
  String _kind = 'utilizador';
  AssistantReply? _report;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _web = DuckDuckGoSearchService();
    _osint = OsintInvestigationService(_web);
  }

  @override
  void dispose() {
    _subjectController.dispose();
    _osint.dispose();
    _web.dispose();
    super.dispose();
  }

  Future<void> _investigate() async {
    final subject = _subjectController.text.trim();
    if (subject.isEmpty || _busy) return;
    final command = switch (_kind) {
      'domínio' => 'OSINT domínio: $subject',
      'IP' => 'OSINT IP: $subject',
      'imagem' => 'OSINT imagem: $subject',
      _ => 'OSINT utilizador: $subject',
    };
    setState(() {
      _busy = true;
      _error = null;
      _report = null;
    });
    try {
      final result = await _osint.investigate(command);
      if (mounted) setState(() => _report = result);
    } catch (error) {
      if (mounted) setState(() => _error = 'A pesquisa falhou: $error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Investigação OSINT')),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Text(
            'Pesquisa em fontes públicas',
            style: TextStyle(fontSize: 20, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 8),
          const Text(
            'A pesquisa usa a Internet e pode consumir dados móveis. '
            'Utiliza apenas informação pública ou que tens autorização para analisar. '
            'Uma correspondência de nome ou imagem não prova identidade.',
            style: TextStyle(color: Color(0xFF9EADC0), height: 1.4),
          ),
          const SizedBox(height: 18),
          DropdownButtonFormField<String>(
            value: _kind,
            decoration: const InputDecoration(labelText: 'Tipo de pesquisa'),
            items: const [
              DropdownMenuItem(value: 'utilizador', child: Text('Nome de utilizador / termo público')),
              DropdownMenuItem(value: 'domínio', child: Text('Domínio')),
              DropdownMenuItem(value: 'IP', child: Text('Endereço IP')),
              DropdownMenuItem(value: 'imagem', child: Text('Descrição de imagem / referências')),
            ],
            onChanged: _busy ? null : (value) {
              if (value != null) setState(() => _kind = value);
            },
          ),
          const SizedBox(height: 12),
          TextField(
            controller: _subjectController,
            enabled: !_busy,
            autocorrect: false,
            decoration: const InputDecoration(
              labelText: 'Termo a pesquisar',
              hintText: 'Ex.: nome público, exemplo.ao ou 8.8.8.8',
              border: OutlineInputBorder(),
            ),
            onSubmitted: (_) => _investigate(),
          ),
          const SizedBox(height: 14),
          FilledButton.icon(
            onPressed: _busy ? null : _investigate,
            icon: _busy
                ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.search),
            label: Text(_busy ? 'A pesquisar fontes públicas…' : 'Pesquisar fontes públicas'),
          ),
          if (_error != null) ...[
            const SizedBox(height: 16),
            Text(_error!, style: const TextStyle(color: Colors.orangeAccent)),
          ],
          if (_report != null) ...[
            const SizedBox(height: 22),
            const Divider(),
            const Text('Relatório', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w600)),
            const SizedBox(height: 10),
            SelectableText(_report!.text, style: const TextStyle(height: 1.45)),
            if (_report!.sources.isNotEmpty) ...[
              const SizedBox(height: 18),
              const Text('Fontes consultadas', style: TextStyle(fontWeight: FontWeight.w600)),
              for (final source in _report!.sources)
                ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.open_in_new, size: 18),
                  title: Text(source.host, overflow: TextOverflow.ellipsis),
                  subtitle: Text(source.toString(), maxLines: 2, overflow: TextOverflow.ellipsis),
                  onTap: () => launchUrlPlaceholder(context, source),
                ),
            ],
          ],
        ],
      ),
    );
  }
}

Future<void> launchUrlPlaceholder(BuildContext context, Uri uri) async {
  // Keep this page independent from platform URL plugins; opening is delegated
  // to the system browser through the app's existing URL launcher dependency.
  final messenger = ScaffoldMessenger.of(context);
  try {
    final launcher = await importUrlLauncher(uri);
    if (!launcher) messenger.showSnackBar(const SnackBar(content: Text('Não foi possível abrir esta fonte.')));
  } catch (_) {
    messenger.showSnackBar(const SnackBar(content: Text('Não foi possível abrir esta fonte.')));
  }
}

Future<bool> importUrlLauncher(Uri uri) async {
  // Implemented in the same package dependency used by the main screen.
  return launchUrlExternal(uri);
}
