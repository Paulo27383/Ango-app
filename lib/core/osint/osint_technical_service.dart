import 'dart:convert';

import 'package:http/http.dart' as http;

/// Public RDAP and DNS-over-HTTPS lookups for a domain supplied by the user.
class OsintTechnicalService {
  OsintTechnicalService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  Future<String> inspectDomain(String domain) async {
    final host = domain.trim().toLowerCase();
    final sections = await Future.wait([
      _rdap(host),
      _dns(host, 'A'),
      _dns(host, 'AAAA'),
      _dns(host, 'MX'),
      _dns(host, 'NS'),
    ]);
    return sections.join('\n\n');
  }

  Future<String> _rdap(String host) async {
    final uri = Uri.https('rdap.org', '/domain/$host');
    try {
      final response = await _client
          .get(uri, headers: const {'Accept': 'application/rdap+json'})
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        return 'RDAP: consulta indisponível (HTTP ${response.statusCode}).';
      }
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) return 'RDAP: resposta inválida.';
      final nameservers = (data['nameservers'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => item['ldhName']?.toString())
          .whereType<String>()
          .take(8)
          .toList();
      final statuses = (data['status'] as List? ?? const [])
          .whereType<String>()
          .take(8)
          .toList();
      final events = (data['events'] as List? ?? const [])
          .whereType<Map>()
          .map((item) => '${item['eventAction']}: ${item['eventDate']}')
          .take(6)
          .toList();
      return [
        'RDAP — ${data['ldhName'] ?? host}',
        if (statuses.isNotEmpty) 'Estados: ${statuses.join(', ')}',
        if (nameservers.isNotEmpty) 'Nameservers: ${nameservers.join(', ')}',
        if (events.isNotEmpty) 'Eventos: ${events.join('; ')}',
        'Fonte: $uri',
      ].join('\n');
    } catch (error) {
      return 'RDAP: falha na consulta ($error).';
    }
  }

  Future<String> _dns(String host, String type) async {
    final uri = Uri.https(
      'cloudflare-dns.com',
      '/dns-query',
      {'name': host, 'type': type},
    );
    try {
      final response = await _client
          .get(uri, headers: const {'Accept': 'application/dns-json'})
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        return 'DNS $type: consulta indisponível (HTTP ${response.statusCode}).';
      }
      final data = jsonDecode(response.body);
      final answers = data is Map ? data['Answer'] : null;
      final values = answers is List
          ? answers
              .whereType<Map>()
              .map((item) => item['data']?.toString())
              .whereType<String>()
              .take(8)
              .toList()
          : <String>[];
      return 'DNS $type: ${values.isEmpty ? 'sem registos devolvidos' : values.join(', ')}\nFonte: $uri';
    } catch (error) {
      return 'DNS $type: falha na consulta ($error).';
    }
  }

  void dispose() => _client.close();
}
