import 'dart:convert';

import 'package:http/http.dart' as http;

/// Public RDAP, DNS-over-HTTPS and certificate-transparency lookups.
class OsintTechnicalService {
  OsintTechnicalService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  Future<String> inspectDomain(String domain) async {
    final host = domain.trim().toLowerCase();
    final results = await Future.wait([
      _rdap(host),
      _certificates(host),
      _dns(host, 'A'),
      _dns(host, 'AAAA'),
      _dns(host, 'MX'),
      _dns(host, 'NS'),
    ]);
    return results.join('\n\n');
  }

  Future<String> inspectIp(String address) => _rdapIp(address.trim());

  Future<String> _rdapIp(String address) async {
    final uri = Uri.https('rdap.org', '/ip/$address');
    try {
      final response = await _client
          .get(uri, headers: const {'Accept': 'application/rdap+json'})
          .timeout(const Duration(seconds: 12));
      if (response.statusCode != 200) {
        return 'RDAP IP: consulta indisponível (HTTP ${response.statusCode}).';
      }
      final data = jsonDecode(response.body);
      if (data is! Map<String, dynamic>) return 'RDAP IP: resposta inválida.';
      final name = data['name']?.toString() ?? 'sem nome';
      final handle = data['handle']?.toString() ?? 'sem identificador';
      final country = data['country']?.toString() ?? 'não indicado';
      final start = data['startAddress']?.toString() ?? '?';
      final end = data['endAddress']?.toString() ?? '?';
      return 'RDAP IP — $address\n'
          'Bloco: $start – $end\n'
          'Entidade: $name ($handle)\n'
          'País indicado no registo: $country\n'
          'Fonte: $uri\n'
          'Nota: dados de registo não representam localização física exacta nem reputação de segurança.';
    } catch (error) {
      return 'RDAP IP: falha na consulta ($error).';
    }
  }

  Future<String> _certificates(String host) async {
    final uri = Uri.https('crt.sh', '/', {'q': '%.$host', 'output': 'json'});
    try {
      final response = await _client.get(uri).timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) {
        return 'Certificados CT: consulta indisponível (HTTP ${response.statusCode}).';
      }
      final decoded = jsonDecode(response.body);
      if (decoded is! List) return 'Certificados CT: resposta inválida.';
      final rows = decoded.whereType<Map>().take(30).map((item) {
        final names = (item['name_value']?.toString() ?? '').replaceAll('\n', ', ');
        return 'ID ${item['id']}: $names (emissão ${item['not_before'] ?? '?'}, expiração ${item['not_after'] ?? '?'})';
      }).toList();
      return 'CERTIFICADOS TRANSPARÊNCIA — ${rows.length} registos apresentados (máximo 30)\n'
          '${rows.isEmpty ? 'Sem registos devolvidos.' : rows.join('\n')}\n'
          'Fonte: $uri\n'
          'Nota: certificados listados não provam que um serviço esteja actualmente activo.';
    } catch (error) {
      return 'Certificados CT: falha na consulta ($error).';
    }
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
      return 'DNS $type: ${values.isEmpty ? 'sem registos devolvidos' : values.join(', ')}\n'
          'Fonte: $uri';
    } catch (error) {
      return 'DNS $type: falha na consulta ($error).';
    }
  }

  void dispose() => _client.close();
}
