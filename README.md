# PODOLSKY AI

Assistente Android em Flutter com conversa por texto e voz, histórico local, ondas animadas, pesquisa Web e ferramentas OSINT de fontes públicas.

## Arquitectura actual

- Flutter + Dart para Android.
- Interface escura com ondas animadas e controlos de texto/voz.
- Inferência remota através de uma API compatível com OpenAI Chat Completions.
- Endereço do servidor, modelo e chave injectados por configuração de build; nunca guardar segredos no repositório.
- Pesquisa Web pública via DuckDuckGo para pedidos de informação actual.
- OSINT inicial integrado na conversa: pesquisa de nomes de utilizador, domínios e descrições de elementos visuais em páginas públicas.
- Histórico de conversas SQLite no dispositivo.
- Acções Android limitadas e sujeitas a confirmação.
- Treino LoRA separado em ambiente GPU; não é executado no telefone.

## Configuração do motor de IA

O APK não inclui nem descarrega um modelo local. Para responder a mensagens normais é necessário um servidor de inferência compatível.

Exemplo de parâmetros de compilação (usar apenas com um servidor próprio ou autorizado; não embutir uma chave privada no APK distribuído):

```bash
flutter build apk --release \
  --dart-define=PODOLSKY_API_BASE_URL=https://SEU-SERVIDOR \
  --dart-define=PODOLSKY_MODEL=podolsky \
  --dart-define=PODOLSKY_API_KEY=SEGREDO
```

Não publicar um APK com uma chave privada partilhada: uma chave embutida pode ser extraída. Em produção, preferir autenticação por utilizador e um backend que proteja as credenciais.

## OSINT — comandos iniciais

Na conversa:

- `OSINT utilizador: nome_de_utilizador`
- `OSINT domínio: exemplo.ao`
- `OSINT imagem: descrição dos elementos visíveis`

Estes comandos executam pesquisas em páginas públicas e apresentam as fontes. Uma correspondência de nome não prova que duas contas pertencem à mesma pessoa. A pesquisa por descrição de imagem não é pesquisa reversa de imagem: carregamento de fotografias, comparação de hashes/visuais e leitura EXIF ainda estão por implementar. Não são pesquisados perfis privados nem contornados controlos de acesso.

## Treino e melhoria do modelo

A preparação LoRA está em `training/`. Só devem entrar exemplos aprovados, com consentimento e proveniência. O treino exige GPU externa; o telefone não treina o modelo.

## Validação e Release

- `.github/workflows/flutter-validation.yml` executa pub get, análise estática e testes na branch de desenvolvimento.
- `.github/workflows/android-release.yml` é manual e gera uma única APK Release depois de análise e testes aprovados.
- Não iniciar a Release enquanto a validação não estiver verde e o servidor de inferência não estiver configurado.
