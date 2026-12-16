import 'dart:convert';
import 'dart:io';

import 'package:http/http.dart' as http;

import '../assistant/assistant_engine.dart';

/// Public, read-only OSINT lookups for DNS records and RDAP registration data.
/// It deliberately excludes private IP ranges and does not expose registrant contacts.
class PublicOsintLookupService {
  PublicOsintLookupService({http.Client? client})
      : _client = client ?? http.Client();

  final http.Client _client;

  Future<AssistantReply> lookupDomain(String input) async {
    final domain = _normalizeDomain(input);
    final dnsTypes = const ['A', 'AAAA', 'CNAME', 'MX', 'NS', 'TXT', 'CAA'];
    final dnsReplies = await Future.wait(
      dnsTypes.map((type) => _lookupDns(domain, type)),
    );
    final dmarcReply = await _lookupDns('_dmarc.$domain', 'TXT');

    final rdapUri = Uri.https('rdap.org', '/domain/$domain');
    final rdapResponse = await _client.get(
      rdapUri,
      headers: const {'accept': 'application/rdap+json, application/json'},
    ).timeout(const Duration(seconds: 15));

    final lines = <String>[
      'Relatório OSINT público — domínio: $domain',
      'Consulta somente de fontes técnicas públicas. Os resultados não provam propriedade nem atividade maliciosa.',
      '',
    ];
    final sources = <Uri>[];

    for (var i = 0; i < dnsTypes.length; i++) {
      final type = dnsTypes[i];
      final reply = dnsReplies[i];
      sources.add(reply.source);
      lines.add('DNS $type:');
      if (reply.records.isEmpty) {
        lines.add('  Sem registos devolvidos nesta consulta.');
      } else {
        for (final record in reply.records) {
          lines.add('  ${record.value} (TTL ${record.ttl}s)');
        }
      }
    }

    sources.add(dmarcReply.source);
    lines.add('');
    lines.add('Política DMARC (_dmarc.$domain):');
    if (dmarcReply.records.isEmpty) {
      lines.add('  Nenhum registo DMARC foi devolvido.');
    } else {
      for (final record in dmarcReply.records) {
        lines.add('  ${record.value}');
      }
    }
    final rootTxt = dnsReplies[dnsTypes.indexOf('TXT')].records;
    final spf = rootTxt.where((record) => record.value.toLowerCase().contains('v=spf1'));
    lines.add('SPF: ${spf.isEmpty ? 'Nenhum registo SPF encontrado na raiz.' : spf.map((r) => r.value).join(' | ')}');

    sources.add(rdapUri);
    lines.add('');
    lines.add('Registo RDAP:');
    if (rdapResponse.statusCode == 200) {
      final data = jsonDecode(rdapResponse.body) as Map<String, dynamic>;
      final name = data['ldhName'];
      if (name is String) lines.add('Nome registado: $name');
      final status = data['status'];
      if (status is List && status.isNotEmpty) {
        lines.add('Estado: ${status.whereType<String>().join(', ')}');
      }
      final nameservers = data['nameservers'];
      if (nameservers is List) {
        final values = nameservers
            .whereType<Map<String, dynamic>>()
            .map((item) => item['ldhName'])
            .whereType<String>()
            .toList();
        if (values.isNotEmpty) lines.add('Servidores de nomes: ${values.join(', ')}');
      }
      final events = data['events'];
      if (events is List) {
        for (final event in events.whereType<Map<String, dynamic>>()) {
          final action = event['eventAction'];
          final date = event['eventDate'];
          if (action is String && date is String) {
            lines.add('${_humanize(action)}: $date');
          }
        }
      }
    } else {
      lines.add('Dados RDAP indisponíveis (HTTP ${rdapResponse.statusCode}).');
    }

    // Certificate Transparency: public certificate issuance records.
    final ctUri = Uri.https('crt.sh', '/', {'q': '%.$domain', 'output': 'json'});
    sources.add(ctUri);
    lines.add('');
    lines.add('Certificados públicos (Certificate Transparency):');
    try {
      final ctResponse = await _client.get(
        ctUri,
        headers: const {'accept': 'application/json'},
      ).timeout(const Duration(seconds: 15));
      if (ctResponse.statusCode == 200) {
        final decoded = jsonDecode(ctResponse.body);
        if (decoded is List) {
          final seen = <String>{};
          var count = 0;
          for (final item in decoded.whereType<Map<String, dynamic>>()) {
            final commonName = item['common_name'];
            final names = item['name_value'];
            final issuer = item['issuer_name'];
            final notBefore = item['not_before'];
            final notAfter = item['not_after'];
            final label = (commonName is String && commonName.isNotEmpty)
                ? commonName
                : (names is String ? names.split('\\n').first : '');
            if (label.isEmpty || !seen.add(label) || count >= 8) continue;
            lines.add('  $label'
                '${issuer is String ? '\\n    Emissor: ${issuer.split(',').first}' : ''}'
                '${notBefore is String ? '\\n    Desde: $notBefore' : ''}'
                '${notAfter is String ? '\\n    Até: $notAfter' : ''}');
            count++;
          }
          if (count == 0) lines.add('  Sem certificados devolvidos nesta consulta.');
        } else {
          lines.add('  Resposta de transparência inválida.');
        }
      } else {
        lines.add('  Fonte de certificados indisponível (HTTP ${ctResponse.statusCode}).');
      }
    } catch (_) {
      lines.add('  Consulta de certificados temporariamente indisponível.');
    }

    lines.add(''); 
    lines.add('Limites: DNS, RDAP e Certificate Transparency mostram dados técnicos públicos. Um certificado emitido não prova que o domínio está ativo, é seguro ou pertence a uma pessoa específica.');

    return AssistantReply(text: lines.join('\n'), sources: sources);
  }

  Future<AssistantReply> lookupIp(String input) async {
    final address = InternetAddress.tryParse(input.trim());
    if (address == null || _isPrivateOrReserved(address)) {
      throw ArgumentError('Indica um endereço IP público válido. Endereços privados, locais ou reservados não são consultados.');
    }

    final uri = Uri.https('rdap.org', '/ip/${address.address}');
    final response = await _client.get(
      uri,
      headers: const {'accept': 'application/rdap+json, application/json'},
    ).timeout(const Duration(seconds: 15));

    final sources = <Uri>[uri];
    final lines = <String>[
      'Relatório OSINT público — IP: ${address.address}',
      'Consulta RDAP da rede publicamente registada.',
    ];
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      for (final field in ['name', 'handle', 'ipVersion', 'startAddress', 'endAddress', 'country', 'type', 'parentHandle']) {
        final value = data[field];
        if (value is String && value.isNotEmpty) {
          lines.add('${_humanize(field)}: $value');
        }
      }
    } else {
      lines.add('Dados RDAP indisponíveis (HTTP ${response.statusCode}).');
    }
    final networkUri = Uri.https('stat.ripe.net', '/data/network-info/data.json', {
      'resource': address.address,
    });
    try {
      final networkResponse = await _client.get(
        networkUri,
        headers: const {'accept': 'application/json'},
      ).timeout(const Duration(seconds: 15));
      if (networkResponse.statusCode == 200) {
        final root = jsonDecode(networkResponse.body);
        if (root is Map<String, dynamic> && root['data'] is Map<String, dynamic>) {
          final data = root['data'] as Map<String, dynamic>;
          final prefix = data['prefix'];
          final holder = data['holder'];
          final asns = data['asns'];
          lines.add('Rede/ASN (RIPEstat):');
          if (prefix is String) lines.add('Prefixo: $prefix');
          if (holder is String) lines.add('Operador registado: $holder');
          if (asns is List && asns.isNotEmpty) {
            lines.add('ASN: ${asns.whereType<num>().map((n) => 'AS${n.toInt()}').join(', ')}');
          }
          sources.add(networkUri);
        }
      }
    } catch (_) {
      lines.add('Dados de prefixo/ASN temporariamente indisponíveis.');
    }
    lines.add('A localização, quando indicada, refere-se ao registo da rede e não à localização física de uma pessoa.');
    return AssistantReply(text: lines.join('\n'), sources: sources);
  }

  Future<_DnsResult> _lookupDns(String domain, String type) async {
    final uri = Uri.https('dns.google', '/resolve', {
      'name': domain,
      'type': type,
    });
    final response = await _client.get(
      uri,
      headers: const {'accept': 'application/json'},
    ).timeout(const Duration(seconds: 12));
    if (response.statusCode != 200) {
      return _DnsResult(source: uri, records: const []);
    }
    final data = jsonDecode(response.body) as Map<String, dynamic>;
    final answers = data['Answer'];
    final records = <_DnsRecord>[];
    if (answers is List) {
      for (final answer in answers.whereType<Map<String, dynamic>>()) {
        final value = answer['data'];
        final ttl = answer['TTL'];
        if (value is String) {
          records.add(_DnsRecord(value, ttl is int ? ttl : 0));
        }
      }
    }
    return _DnsResult(source: uri, records: records);
  }

  String _normalizeDomain(String input) {
    var value = input.trim().toLowerCase();
    final parsed = Uri.tryParse(value.contains('://') ? value : 'https://$value');
    if (parsed != null && parsed.host.isNotEmpty) value = parsed.host;
    value = value.replaceFirst(RegExp(r'\.$'), '');
    final valid = RegExp(
      r'^(?=.{1,253}$)(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$',
    ).hasMatch(value);
    if (!valid) throw ArgumentError('Domínio inválido. Usa um nome público como example.com.');
    return value;
  }

  bool _isPrivateOrReserved(InternetAddress address) {
    final bytes = address.rawAddress;
    if (address.type == InternetAddressType.IPv4) {
      final a = bytes[0], b = bytes[1], c = bytes[2];
      return a == 0 || a == 10 || a == 127 || a >= 224 ||
          (a == 100 && b >= 64 && b <= 127) ||
          (a == 169 && b == 254) ||
          (a == 172 && b >= 16 && b <= 31) ||
          (a == 192 && (b == 0 || b == 168)) ||
          (a == 198 && (b == 18 || b == 19 || (b == 51 && c == 100))) ||
          (a == 203 && b == 0 && c == 113);
    }
    final allZero = bytes.every((byte) => byte == 0);
    final loopback = bytes.take(bytes.length - 1).every((byte) => byte == 0) &&
        bytes.last == 1;
    final uniqueLocal = (bytes[0] & 0xfe) == 0xfc;
    final linkLocal = bytes[0] == 0xfe && (bytes[1] & 0xc0) == 0x80;
    return allZero || loopback || uniqueLocal || linkLocal;
  }

  String _humanize(String value) => value
      .replaceAllMapped(RegExp(r'([A-Z])'), (match) => ' ${match[1]}')
      .replaceAll('_', ' ')
      .trim();

  void dispose() => _client.close();
}

class _DnsResult {
  const _DnsResult({required this.source, required this.records});
  final Uri source;
  final List<_DnsRecord> records;
}

class _DnsRecord {
  const _DnsRecord(this.value, this.ttl);
  final String value;
  final int ttl;
}
