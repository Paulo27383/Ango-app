# PODOLSKY AI

Assistente Android Flutter com uma única interface de conversa e inferência exclusivamente na nuvem através de Cloudflare Workers AI.

## Funcionalidades

- Conversa com o cérebro Cloudflare AI.
- Pesquisa Web pública quando necessária, com fontes.
- Ferramentas OSINT públicas para domínios, IPs e nomes de utilizador.
- Análise visual de imagens após consentimento explícito.
- Extração local de metadados EXIF antes do envio da imagem sanitizada.
- Histórico de conversas guardado no telefone.
- Entrada e saída de voz através dos serviços Android.

## Arquitetura

- **Aplicação:** Flutter + Dart para Android.
- **IA:** exclusivamente Cloudflare Workers AI; sem modelo local, sem instalador de modelos e sem fallback pago.
- **Credenciais:** token de acesso guardado no armazenamento protegido do Android.
- **Release:** compilação Android Release através do GitHub Actions.

A quota gratuita do Workers AI é limitada. Quando o serviço estiver indisponível ou a quota terminar, a aplicação informa a falha e não muda para um modelo local nem para um fornecedor pago.

## Compilar

```bash
flutter pub get
flutter analyze
flutter test
flutter build apk --release
``
