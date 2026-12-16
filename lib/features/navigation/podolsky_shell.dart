import 'package:flutter/material.dart';

import '../../main.dart' show AssistantHomePage;

/// Main navigation for the five approved PODOLSKY areas.
/// Pages marked "Em preparação" are intentionally not presented as working tools.
class PodolskyShell extends StatefulWidget {
  const PodolskyShell({super.key});

  @override
  State<PodolskyShell> createState() => _PodolskyShellState();
}

class _PodolskyShellState extends State<PodolskyShell> {
  int _selectedIndex = 0;

  static const _sections = <_SectionData>[
    _SectionData(
      title: 'Memória',
      subtitle: 'O que a PODOLSKY pode recordar',
      description:
          'O histórico de conversas já é guardado localmente. A memória de longo prazo deverá guardar apenas informações e projetos que aprovares.',
      icon: Icons.psychology_alt_outlined,
      available: true,
      status: 'Histórico local disponível',
      features: [
        'Consultar conversas recentes',
        'Apagar o histórico nas definições',
        'Memória aprovada e editável: em preparação',
      ],
    ),
    _SectionData(
      title: 'Ferramentas',
      subtitle: 'Capacidades disponíveis e futuras',
      description:
          'A PODOLSKY só deve executar operações através de ferramentas ligadas e autorizadas. Não apresentamos capacidades futuras como se já funcionassem.',
      icon: Icons.build_outlined,
      available: false,
      status: 'Integrações em preparação',
      features: [
        'Ações Android limitadas: abrir aplicações compatíveis após confirmação',
        'Pesquisa web integrada no cérebro cloud: por validar',
        'Ações externas: exigem ligação, permissões e confirmação',
      ],
    ),
    _SectionData(
      title: 'Laboratório',
      subtitle: 'Transformar ideias em projetos',
      description:
          'Espaço planeado para organizar aplicações, analisar código, acompanhar erros e consultar o estado das compilações.',
      icon: Icons.code_rounded,
      available: false,
      status: 'Área em preparação',
      features: [
        'Planeamento de aplicações',
        'Análise e correção de código',
        'Acompanhamento de GitHub Actions',
      ],
    ),
    _SectionData(
      title: 'Identidade e controlo',
      subtitle: 'Criador, segurança e permissões',
      description:
          'A identidade do criador será protegida por autenticação real. Uma mensagem no chat ou um nome guardado no telefone não prova, por si só, a propriedade da conta.',
      icon: Icons.admin_panel_settings_outlined,
      available: false,
      status: 'Autenticação do criador por implementar',
      features: [
        'Registo inicial do proprietário',
        'Verificação de identidade no servidor',
        'Permissões administrativas e sessões seguras',
        'Confirmação antes de ações importantes',
      ],
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final pages = <Widget>[
      const AssistantHomePage(),
      _SectionPage(data: _sections[0]),
      _SectionPage(data: _sections[1]),
      _SectionPage(data: _sections[2]),
      _SectionPage(data: _sections[3]),
    ];

    return Scaffold(
      backgroundColor: const Color(0xFF070A12),
      body: IndexedStack(index: _selectedIndex, children: pages),
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedIndex,
        onDestinationSelected: (index) =>
            setState(() => _selectedIndex = index),
        backgroundColor: const Color(0xFF101827),
        indicatorColor: const Color(0xFF25415B),
        labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.chat_bubble_outline),
            selectedIcon: Icon(Icons.chat_bubble),
            label: 'Comando',
          ),
          NavigationDestination(
            icon: Icon(Icons.psychology_alt_outlined),
            label: 'Memória',
          ),
          NavigationDestination(
            icon: Icon(Icons.build_outlined),
            label: 'Ferramentas',
          ),
          NavigationDestination(
            icon: Icon(Icons.code_rounded),
            label: 'Laboratório',
          ),
          NavigationDestination(
            icon: Icon(Icons.admin_panel_settings_outlined),
            label: 'Controlo',
          ),
        ],
      ),
    );
  }
}

class _SectionData {
  const _SectionData({
    required this.title,
    required this.subtitle,
    required this.description,
    required this.icon,
    required this.available,
    required this.status,
    required this.features,
  });

  final String title;
  final String subtitle;
  final String description;
  final IconData icon;
  final bool available;
  final String status;
  final List<String> features;
}

class _SectionPage extends StatelessWidget {
  const _SectionPage({required this.data});

  final _SectionData data;

  @override
  Widget build(BuildContext context) {
    final statusColor = data.available
        ? const Color(0xFF75D6A2)
        : const Color(0xFFFFC66D);

    return Scaffold(
      backgroundColor: const Color(0xFF070A12),
      appBar: AppBar(
        backgroundColor: const Color(0xFF070A12),
        title: const Text(
          'PODOLSKY',
          style: TextStyle(letterSpacing: 3, fontWeight: FontWeight.w600),
        ),
      ),
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(22, 18, 22, 28),
          children: [
            Icon(data.icon, size: 48, color: const Color(0xFF8BE9FF)),
            const SizedBox(height: 18),
            Text(
              data.title,
              style: const TextStyle(
                fontSize: 26,
                fontWeight: FontWeight.w700,
                color: Color(0xFFDCEBFA),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              data.subtitle,
              style: const TextStyle(color: Color(0xFF8BE9FF), fontSize: 14),
            ),
            const SizedBox(height: 18),
            Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: const Color(0xFF101827),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0x334F7799)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.circle, size: 10, color: statusColor),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      data.status,
                      style: TextStyle(
                        color: statusColor,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Text(
              data.description,
              style: const TextStyle(
                color: Color(0xFFB7C8DA),
                height: 1.5,
                fontSize: 14,
              ),
            ),
            const SizedBox(height: 24),
            const Text(
              'CAPACIDADES',
              style: TextStyle(
                color: Color(0xFF8292A8),
                letterSpacing: 1.5,
                fontSize: 11,
                fontWeight: FontWeight.w700,
              ),
            ),
            const SizedBox(height: 10),
            for (final feature in data.features)
              Container(
                margin: const EdgeInsets.only(bottom: 9),
                padding: const EdgeInsets.all(13),
                decoration: BoxDecoration(
                  color: const Color(0xFF101827),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Icon(
                      Icons.arrow_right_rounded,
                      color: Color(0xFF8BE9FF),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        feature,
                        style: const TextStyle(
                          color: Color(0xFFDCEBFA),
                          height: 1.4,
                        ),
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
}
