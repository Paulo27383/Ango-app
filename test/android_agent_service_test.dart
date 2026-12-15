import 'package:flutter_test/flutter_test.dart';
import 'package:podolsky/core/agent/android_agent_service.dart';

void main() {
  final agent = AndroidAgentService();

  test('phone command only proposes opening the dialer', () {
    final action = agent.propose('ligar para +244 923 456 789');

    expect(action, isNotNull);
    expect(action!.type, AndroidActionType.phone);
    expect(action.uri.scheme, 'tel');
    expect(action.uri.path, '+244923456789');
  });

  test('SMS command proposes composer and does not send', () {
    final action = agent.propose('sms para 923456789');

    expect(action, isNotNull);
    expect(action!.type, AndroidActionType.sms);
    expect(action.uri.scheme, 'sms');
  });

  test('website command only accepts web URLs', () {
    final action = agent.propose('abrir site example.com');

    expect(action, isNotNull);
    expect(action!.uri.scheme, 'https');
    expect(action.uri.host, 'example.com');
  });

  test('email and map commands produce safe external proposals', () {
    final email = agent.propose('email para pessoa@example.com');
    final map = agent.propose('mapa Luanda');

    expect(email?.uri.scheme, 'mailto');
    expect(map?.uri.host, 'www.google.com');
    expect(map?.type, AndroidActionType.maps);
  });

  test('unrecognized or risky command is not proposed', () {
    expect(agent.propose('apaga todas as minhas mensagens'), isNull);
    expect(agent.propose('instala esta aplicação sem perguntar'), isNull);
  });
}
