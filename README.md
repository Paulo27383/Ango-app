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
- Servidor de inferência de referência em `server/`, separado do APK.
- Treino LoRA separado em ambiente GPU; não é executado no telefone.

## Configuração do motor de IA

O APK não inclui nem descarrega um modelo local. Para responder a mensagens normais é necessário um servidor de inferência compatível. Foi acrescentado um ponto de partida auto-hospedado em `server/`; ainda não está implantado nem online.

Exemplo de parâmetros de compilação (usar apenas com um servidor próprio ou autorizado; não embutir uma chave privada no APK distribuído):

```bash
flutter build apk --release \
  --dart-define=PODOLSKY_API_BASE_URL=https://SEU-SERVIDOR \
  --dart-define=PODOLSKY_MODEL=podolsky \
  --dart-define=PODOLSKY_API_KEY=SEGREDO
```

Uma chave partilhada embutida no APK pode ser extraída. O workflow manual exige `PODOLSKY_API_BASE_URL` e `PODOLSKY_API_KEY` apenas para APK de teste privado; nunca distribuir esse APK publicamente. Em produção, implementar autenticação por utilizador e um gateway que proteja as credenciais.

## Servidor próprio de IA

Consultar `server/README.md` para Docker Compose, modelo inicial e configuração. A configuração de referência usa CPU e pode ser lenta. Antes de distribuir a app, colocar o serviço atrás de HTTPS e implementar autenticação individual; uma chave partilhada dentro do APK pode ser extraída.

## OSINT — comandos iniciais

Na conversa:

- `OSINT utilizador: nome_de_utilizador`
- `OSINT domínio: exemplo.ao`
- `OSINT imagem: descrição dos elementos visíveis`

Estes comandos executam pesquisas em páginas públicas e apresentam as fontes. Uma correspondência de nome não prova que duas contas pertencem à mesma pessoa. A pesquisa por descrição de imagem não é pesquisa reversa de imagem: carregamento de fotografias, comparação de hashes/visuais e leitura EXIF ainda estão por implementar. Não são pesquisados perfis privados nem contornados controlos de acesso.

## Avaliação de raciocínio composicional

- `training/evaluation/pt-AO-compositional.jsonl` contém casos reservados que exigem combinar várias condições, cálculos ou limites de segurança.
- Estes casos são mantidos separados do corpus de treino e da avaliação base; os testes verificam IDs e prompts distintos.
- O relatório do avaliador regista respostas para revisão humana. Não atribui uma pontuação automática de inteligência nem prova generalização.
- Uma melhoria só deve ser aceite depois de comparar checkpoints com o mesmo conjunto reservado, rever exactidão, segurança, clareza e português de Angola, e documentar erros.

## Treino e melhoria do modelo

A preparação LoRA está em `training/`. Só devem entrar exemplos aprovados, com consentimento e proveniência. O treino exige GPU externa; o telefone não treina o modelo.

## Validação e Release

- `.github/workflows/flutter-validation.yml` executa pub get, análise estática e testes na branch de desenvolvimento.
- `.github/workflows/android-release.yml` é manual e gera uma única APK Release depois de análise e testes aprovados.
- Não iniciar a Release enquanto a validação não estiver verde e o servidor de inferência não estiver configurado.

## Estado do cérebro na nuvem

A etapa de treino do Transformer foi saltada. O backend agora usa uma interface neutra
de fornecedor, mas nenhum motor de inferência está configurado ou activo. Por isso,
`GET /health` distingue a API disponível do cérebro indisponível, e o chat responde
HTTP 503 até existir um fornecedor real aprovado. Não há respostas geradas por pesos
aleatórios.

As sessões do servidor emitem apenas identificadores temporários; não guardam o texto
das conversas. A memória tem apenas um esquema com consentimento e expiração, sem
base de dados nem persistência activa. Nenhum serviço pago foi activado e nada foi
publicado. Ver `server/README.md` e `server/CLOUD_BRAIN_ARCHITECTURE.md`.
