import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:podolsky/core/osint/osint_technical_service.dart';

void main() {
  test('collects RDAP and DNS evidence without external network access', () async {
    final client = MockClient((request) async {
      if (request.url.host == 'crt.sh') {
        return http.Response(jsonEncode([{'id': 42, 'name_value': 'example.ao\\nwww.example.ao', 'not_before': '2025-01-01', 'not_after': '2026-01-01'}]), 200);
      }
      if (request.url.path.startsWith('/ip/')) {
        return http.Response(jsonEncode({'name': 'Example Network', 'handle': 'NET-EXAMPLE', 'country': 'US', 'startAddress': '8.8.8.0', 'endAddress': '8.8.8.255'}), 200);
      }
      if (request.url.host == 'rdap.org') {
        return http.Response(
          jsonEncode({
            'ldhName': 'example.ao',
            'status': ['active'],
            'nameservers': [{'ldhName': 'ns1.example.ao'}],
            'events': [{'eventAction': 'registration', 'eventDate': '2025-01-01T00:00:00Z'}],
          }),
          200,
          headers: {'content-type': 'application/rdap+json'},
        );
      }
      final type = request.url.queryParameters['type'];
      return http.Response(
        jsonEncode({
          'Answer': [{'data': type == 'MX' ? 'mail.example.ao' : '192.0.2.1'}],
        }),
        200,
        headers: {'content-type': 'application/dns-json'},
      );
    });
    final service = OsintTechnicalService(client: client);

    final report = await service.inspectDomain('example.ao');

    expect(report, contains('RDAP — example.ao'));
    expect(report, contains('ns1.example.ao'));
    expect(report, contains('DNS A: 192.0.2.1'));
    expect(report, contains('DNS MX: mail.example.ao'));
    expect(report, contains('CERTIFICADOS TRANSPARÊNCIA'));
    expect(report, contains('www.example.ao'));
    final ipReport = await service.inspectIp('8.8.8.8');
    expect(ipReport, contains('Example Network'));
    expect(ipReport, contains('não representam localização física exacta'));
    service.dispose();
  });
}
