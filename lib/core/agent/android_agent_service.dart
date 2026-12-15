import 'package:url_launcher/url_launcher.dart';

enum AndroidActionType { phone, sms, email, maps, website }

class AndroidActionProposal {
  const AndroidActionProposal({
    required this.type,
    required this.target,
    required this.description,
    required this.uri,
  });

  final AndroidActionType type;
  final String target;
  final String description;
  final Uri uri;
}

/// A deliberately limited Android agent. It never executes actions on its own:
/// the UI must obtain explicit confirmation before calling execute().
class AndroidAgentService {
  AndroidActionProposal? propose(String command) {
    final text = command.trim();

    final phone = RegExp(
      r'^(?:liga|ligar|telefonar)(?:\s+para)?\s+([+0-9][0-9\s()-]{5,})$',
      caseSensitive: false,
    ).firstMatch(text);
    if (phone != null) {
      final number = phone.group(1)!.replaceAll(RegExp(r'[^+0-9]'), '');
      return AndroidActionProposal(
        type: AndroidActionType.phone,
        target: number,
        description: 'Abrir o marcador para ligar para $number',
        uri: Uri(scheme: 'tel', path: number),
      );
    }

    final sms = RegExp(
      r'^(?:sms|mensagem|enviar mensagem)(?:\s+para)?\s+([+0-9][0-9\s()-]{5,})$',
      caseSensitive: false,
    ).firstMatch(text);
    if (sms != null) {
      final number = sms.group(1)!.replaceAll(RegExp(r'[^+0-9]'), '');
      return AndroidActionProposal(
        type: AndroidActionType.sms,
        target: number,
        description: 'Abrir mensagens para $number (sem enviar automaticamente)',
        uri: Uri(scheme: 'sms', path: number),
      );
    }

    final email = RegExp(
      r'^(?:email|e-mail)(?:\s+para)?\s+([^\s@]+@[^\s@]+\.[^\s@]+)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (email != null) {
      final address = email.group(1)!;
      return AndroidActionProposal(
        type: AndroidActionType.email,
        target: address,
        description: 'Abrir a aplicação de email para $address',
        uri: Uri(scheme: 'mailto', path: address),
      );
    }

    final map = RegExp(
      r'^(?:mapa|maps|localizar|procurar no mapa)\s+(.+)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (map != null) {
      final place = map.group(1)!.trim();
      return AndroidActionProposal(
        type: AndroidActionType.maps,
        target: place,
        description: 'Abrir o mapa para procurar $place',
        uri: Uri.https(
          'www.google.com',
          '/maps/search/',
          {'api': '1', 'query': place},
        ),
      );
    }

    final web = RegExp(
      r'^(?:abrir site|visitar site)\s+((?:https?://)?[a-z0-9.-]+\.[a-z]{2,}(?:/[^ ]*)?)$',
      caseSensitive: false,
    ).firstMatch(text);
    if (web != null) {
      final raw = web.group(1)!;
      final uri = Uri.tryParse(
        raw.startsWith('http') ? raw : 'https://$raw',
      );
      if (uri != null && (uri.scheme == 'https' || uri.scheme == 'http')) {
        return AndroidActionProposal(
          type: AndroidActionType.website,
          target: uri.host,
          description: 'Abrir o site ${uri.host}',
          uri: uri,
        );
      }
    }

    return null;
  }

  Future<bool> execute(AndroidActionProposal proposal) async {
    if (![
      'tel',
      'sms',
      'mailto',
      'https',
      'http',
    ].contains(proposal.uri.scheme)) {
      throw ArgumentError('Tipo de ação não permitido.');
    }
    return launchUrl(
      proposal.uri,
      mode: LaunchMode.externalApplication,
    );
  }
}
