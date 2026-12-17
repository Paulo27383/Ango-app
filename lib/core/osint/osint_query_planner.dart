import 'dart:io';

/// Builds bounded public-source OSINT search queries.
class OsintSearchPlan {
  const OsintSearchPlan({
    required this.subject,
    required this.queries,
    required this.scope,
  });

  final String subject;
  final List<String> queries;
  final String scope;
}

class OsintQueryPlanner {
  const OsintQueryPlanner();

  OsintSearchPlan username(String value) {
    final handle = value.trim().replaceFirst(RegExp(r'^@'), '');
    if (!RegExp(r'^[A-Za-z0-9._-]{1,64}$').hasMatch(handle)) {
      throw ArgumentError(
        'O nome de utilizador deve ter entre 1 e 64 caracteres: letras, números, ponto, hífen ou underscore.',
      );
    }
    return OsintSearchPlan(
      subject: handle,
      scope: 'Presença pública associada ao nome de utilizador; resultados podem ser incompletos e correspondências não provam identidade.',
      queries: [
        'site:facebook.com "$handle" OR site:instagram.com "$handle"',
        'site:tiktok.com "$handle" OR site:x.com "$handle"',
        'site:linkedin.com "$handle" OR site:youtube.com "$handle"',
        'site:reddit.com "$handle" OR "$handle" username profile',
      ],
    );
  }

  OsintSearchPlan domain(String value) {
    final host = value.trim().toLowerCase()
        .replaceFirst(RegExp(r'^https?://'), '').split('/').first;
    final validDomain = RegExp(
      r'^(?=.{1,253}$)(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$',
    ).hasMatch(host);
    if (!validDomain) {
      throw ArgumentError('Indica um domínio válido, por exemplo exemplo.ao.');
    }
    return OsintSearchPlan(
      subject: host,
      scope: 'Informação técnica e páginas publicamente indexadas do domínio; resultados podem estar desactualizados.',
      queries: [
        'site:$host',
        '"$host" (security OR DNS OR certificate OR breach)',
        '"$host" filetype:pdf OR filetype:doc OR filetype:xlsx',
      ],
    );
  }

  OsintSearchPlan ipAddress(String value) {
    final address = value.trim();
    if (InternetAddress.tryParse(address) == null) {
      throw ArgumentError('Indica um endereço IPv4 ou IPv6 válido.');
    }
    return OsintSearchPlan(
      subject: address,
      scope: 'Informação pública de registo do endereço IP. País do registo não é localização exacta nem atribuição de actividade a uma pessoa.',
      queries: [
        '"$address" (IP OR ASN OR abuse OR reputation)',
        '"$address" site:abuseipdb.com OR site:virustotal.com',
      ],
    );
  }

  OsintSearchPlan publicSearch(String query) {
    final value = query.trim();
    if (value.isEmpty || value.length > 180) {
      throw ArgumentError('A pesquisa deve ter entre 1 e 180 caracteres.');
    }
    return OsintSearchPlan(
      subject: value,
      scope: 'Pesquisa em páginas públicas indexadas. Os resultados são pistas, não prova de identidade nem confirmação de alegações.',
      queries: [value, '\"$value\"'],
    );
  }

  OsintSearchPlan imageWebReferences(String description) {
    final clue = description.trim();
    if (clue.isEmpty) throw ArgumentError('Descreve a imagem ou os elementos visíveis.');
    return OsintSearchPlan(
      subject: clue,
      scope: 'Pesquisa por descrição visual e páginas públicas. Não identifica uma pessoa nem garante encontrar todas as cópias da imagem.',
      queries: [
        '"$clue" imagem OR photo',
        '"$clue" (site:images.google.com OR site:bing.com/images)',
      ],
    );
  }
}
