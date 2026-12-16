// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../../core/memory/local_memory_store.dart';

class MemoryWorkspacePage extends StatefulWidget {
  const MemoryWorkspacePage({super.key});

  @override
  State<MemoryWorkspacePage> createState() => _MemoryWorkspacePageState();
}

class _MemoryWorkspacePageState extends State<MemoryWorkspacePage> {
  final _controller = TextEditingController();
  final _store = LocalMemoryStore();
  List<LocalMemoryEntry> _entries = const [];
  bool _consent = false;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    try {
      final entries = await _store.list();
      if (mounted) {
        setState(() {
          _entries = entries;
          _loading = false;
          _error = null;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _loading = false;
          _error = 'Armazenamento seguro indisponível: $error';
        });
      }
    }
  }

  Future<void> _save() async {
    try {
      await _store.saveWithConsent(_controller.text, consent: _consent);
      _controller.clear();
      if (!mounted) return;
      setState(() => _consent = false);
      await _refresh();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Memória guardada apenas neste telefone.')),
        );
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Não foi possível guardar: $error')),
        );
      }
    }
  }

  Future<void> _delete(LocalMemoryEntry entry) async {
    await _store.delete(entry.id);
    await _refresh();
  }

  Future<void> _clearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Apagar todas as memórias aprovadas?'),
        content: const Text('Esta ação é permanente e não apaga o histórico de conversas.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancelar')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Apagar tudo')),
        ],
      ),
    );
    if (confirmed == true) {
      await _store.clear();
      await _refresh();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Memória aprovada'),
        actions: [
          IconButton(
            tooltip: 'Apagar todas as memórias',
            onPressed: _entries.isEmpty ? null : _clearAll,
            icon: const Icon(Icons.delete_sweep_outlined),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(18),
        children: [
          const Text('Tu decides o que a PODOLSKY pode recordar.',
              style: TextStyle(fontSize: 19, fontWeight: FontWeight.w600)),
          const SizedBox(height: 8),
          const Text(
            'Nada é recolhido automaticamente das conversas. O texto só é guardado após consentimento e fica no armazenamento seguro Android. Por padrão não é enviado à nuvem; só será transmitido se ativares a opção numa mensagem e confirmares o envio ao servidor de IA. Expira após 30 dias.',
            style: TextStyle(color: Color(0xFF9EADC0), height: 1.4),
          ),
          const SizedBox(height: 18),
          TextField(
            controller: _controller,
            minLines: 2,
            maxLines: 5,
            maxLength: 2000,
            onChanged: (_) => setState(() {}),
            decoration: const InputDecoration(
              labelText: 'Informação que autorizas guardar',
              hintText: 'Escreve apenas uma preferência ou informação útil…',
              border: OutlineInputBorder(),
            ),
          ),
          CheckboxListTile(
            contentPadding: EdgeInsets.zero,
            value: _consent,
            onChanged: (value) => setState(() => _consent = value ?? false),
            title: const Text('Autorizo guardar este texto neste telefone por 30 dias.'),
            controlAffinity: ListTileControlAffinity.leading,
          ),
          FilledButton.icon(
            onPressed: _consent && _controller.text.trim().isNotEmpty ? _save : null,
            icon: const Icon(Icons.lock_outline),
            label: const Text('Guardar memória aprovada'),
          ),
          const SizedBox(height: 24),
          const Divider(),
          Row(
            children: [
              const Expanded(child: Text('Memórias guardadas', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
              Text('${_entries.length}/100', style: const TextStyle(color: Color(0xFF9EADC0))),
            ],
          ),
          if (_loading) const Padding(
            padding: EdgeInsets.all(20),
            child: Center(child: CircularProgressIndicator()),
          ),
          if (_error != null) Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(_error!, style: const TextStyle(color: Colors.orangeAccent)),
          ),
          if (!_loading && _entries.isEmpty && _error == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: Text('Ainda não existem memórias aprovadas.'),
            ),
          for (final entry in _entries)
            Card(
              child: ListTile(
                title: Text(entry.content),
                subtitle: Text('Expira em ${entry.expiresAt.toLocal().toString().substring(0, 16)}'),
                trailing: IconButton(
                  tooltip: 'Apagar esta memória',
                  icon: const Icon(Icons.delete_outline),
                  onPressed: () => _delete(entry),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
