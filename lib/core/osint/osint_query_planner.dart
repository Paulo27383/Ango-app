import 'dart:io';

/// Builds bounded public-source OSINT search queries.
/// This is a query planner, not a people-identification or private-data tool.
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
    if (handle.isEmpty) throw ArgumentError('Indica um nome de utilizador.');
    return OsintSearchPlan(
      subject: handle,
      scope: 'Presença pública associada ao nome de utilizador; correspondências não provam identidade.',
      queries: [
        '"$handle" (site:facebook.com OR site:instagram.com OR site:tiktok.com)',
        '"$handle" (site:x.com OR site:linkedin.com OR site:youtube.com OR site:reddit.com)',
        '"$handle" perfil OR account OR username',
      ],
    );
  }

  OsintSearchPlan domain(String value) {
    final host = value.trim().toLowerCase().replaceFirst(RegExp(r'^https?://'), '').split('/').first;
    if (!RegExp(r'^(?=.{1,253}$)(?:[a-z0-9](?:[a-z0-9-]{0,61}[a-z0-9])?\\.)+[a-z]{2,63}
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
).hasMatch(host)) {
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
