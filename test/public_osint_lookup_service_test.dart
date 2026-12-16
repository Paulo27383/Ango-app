import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:podolsky/core/osint/public_osint_lookup_service.dart';

void main() {
  test('domain lookup returns DNS, RDAP metadata and source links', () async {
    final client = MockClient((request) async {
      if (request.url.host == 'crt.sh') {
        return http.Response(jsonEncode([
          {'common_name': 'example.com', 'name_value': 'example.com', 'issuer_name': 'Example CA, O=Test', 'not_before': '2026-01-01', 'not_after': '2027-01-01'},
        ]), 200, headers: {'content-type': 'application/json'});
      }
      if (request.url.host == 'dns.google') {
        final type = request.url.queryParameters['type'];
        final name = request.url.queryParameters['name'];
        final record = name == '_dmarc.example.com'
            ? 'v=DMARC1; p=reject'
            : switch (type) {
          'A' => '93.184.216.34',
          'AAAA' => '2606:2800:220:1:248:1893:25c8:1946',
          'CNAME' => 'alias.example.com.',
          'MX' => '10 mail.example.com.',
          'TXT' => 'v=spf1 -all',
          'CAA' => '0 issue letsencrypt.org',
          _ => 'ns1.example.com.',
        };
        return http.Response(
          jsonEncode({
            'Status': 0,
            'Answer': [
              {'type': 1, 'TTL': 300, 'data': record},
            ],
          }),
          200,
          headers: {'content-type': 'application/json'},
        );
      }
      return http.Response(
        jsonEncode({
          'ldhName': 'example.com',
          'status': ['active'],
          'nameservers': [
            {'ldhName': 'a.iana-servers.net'},
          ],
          'events': [
            {'eventAction': 'registration', 'eventDate': '1995-08-14T04:00:00Z'},
          ],
        }),
        200,
        headers: {'content-type': 'application/rdap+json'},
      );
    });
    final service = PublicOsintLookupService(client: client);

    final result = await service.lookupDomain('https://example.com/path');

    expect(result.text, contains('93.184.216.34'));
    expect(result.text, contains('a.iana-servers.net'));
    expect(result.text, contains('1995-08-14'));
    expect(result.sources, hasLength(10));
    expect(result.text, contains('Certificados públicos'));
    expect(result.text, contains('Example CA'));
    expect(result.text, contains('Política DMARC'));
    expect(result.text, contains('SPF: v=spf1 -all'));
    expect(result.text, contains('v=DMARC1; p=reject'));
    expect(result.text, contains('alias.example.com.'));
    expect(result.text, contains('letsencrypt.org'));
    service.dispose();
  });

  test('rejects invalid domain names before making requests', () async {
    var calls = 0;
    final service = PublicOsintLookupService(
      client: MockClient((_) async {
        calls++;
        return http.Response('{}', 200);
      }),
    );

    await expectLater(
      service.lookupDomain('localhost'),
      throwsA(isA<ArgumentError>()),
    );
    expect(calls, 0);
    service.dispose();
  });

  test('public IP lookup includes RIPEstat ASN and source link', () async {
    final client = MockClient((request) async {
      if (request.url.host == 'rdap.org') {
        return http.Response(jsonEncode({
          'name': 'Example Network',
          'handle': 'NET-EXAMPLE',
          'ipVersion': 'v4',
          'startAddress': '93.184.216.0',
          'endAddress': '93.184.216.255',
          'country': 'US',
        }), 200);
      }
      if (request.url.host == 'stat.ripe.net') {
        return http.Response(jsonEncode({
          'data': {
            'prefix': '93.184.216.0/24',
            'holder': 'Example Transit',
            'asns': [64500],
          },
        }), 200);
      }
      return http.Response('{}', 404);
    });
    final service = PublicOsintLookupService(client: client);
    final result = await service.lookupIp('93.184.216.34');
    expect(result.text, contains('AS64500'));
    expect(result.text, contains('Example Transit'));
    expect(result.sources, hasLength(2));
    service.dispose();
  });

  test('refuses private IP addresses', () async {
    var calls = 0;
    final service = PublicOsintLookupService(
      client: MockClient((_) async {
        calls++;
        return http.Response('{}', 200);
      }),
    );

    await expectLater(
      service.lookupIp('192.168.1.10'),
      throwsA(isA<ArgumentError>()),
    );
    expect(calls, 0);
    service.dispose();
  });
}
