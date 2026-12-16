import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:podolsky/core/osint/osint_technical_service.dart';

void main() {
  test('domain inspection includes certificate transparency results', () async {
    final client = MockClient((request) async {
      if (request.url.host == 'rdap.org') {
        return http.Response(jsonEncode({'ldhName': 'example.ao'}), 200);
      }
      if (request.url.host == 'crt.sh') {
        return http.Response(jsonEncode([
          {
            'id': 42,
            'name_value': 'example.ao\\nwww.example.ao',
            'not_before': '2025-01-01',
            'not_after': '2026-01-01',
          }
        ]), 200);
      }
      return http.Response(jsonEncode({'Answer': []}), 200);
    });
    final service = OsintTechnicalService(client: client);
    final report = await service.inspectDomain('example.ao');
    expect(report, contains('CERTIFICADOS TRANSPARÊNCIA'));
    expect(report, contains('www.example.ao'));
    service.dispose();
  });

  test('IP inspection reports registration range and source caveat', () async {
    final client = MockClient((request) async => http.Response(
      jsonEncode({
        'name': 'Example Network',
        'handle': 'NET-8-8-8-0-1',
        'country': 'US',
        'startAddress': '8.8.8.0',
        'endAddress': '8.8.8.255',
      }),
      200,
    ));
    final service = OsintTechnicalService(client: client);
    final report = await service.inspectIp('8.8.8.8');
    expect(report, contains('Example Network'));
    expect(report, contains('não é localização física exacta'));
    service.dispose();
  });
}
