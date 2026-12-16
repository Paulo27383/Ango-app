# PODOLSKY AI — estado de implementação

## Implementado nesta branch
- UI Flutter escura com ondas animadas, texto, entrada de voz, TTS e histórico SQLite.
- Removido o carregador, instalador, dependência e metadados do modelo GGUF local. A aplicação já não tenta descarregar 219 MB nem inicializar llama.cpp.
- Criado provider remoto compatível com OpenAI Chat Completions. O endpoint, modelo e token são injectados com `--dart-define`; não existe chave de servidor guardada no repositório.
- Mensagens normais seguem para o motor remoto configurado. Perguntas de actualidade podem passar pela pesquisa Web; se o servidor remoto não estiver configurado, a app apresenta os resultados públicos sem síntese.
- Pesquisa pública via DuckDuckGo HTML com fontes clicáveis.
- Primeira camada OSINT integrada na conversa: comandos para pesquisa pública de nomes de utilizador, domínios, endereços IP e descrições de elementos visuais. O comando `OSINT IP:` está agora ligado ao encaminhamento do chat. As pesquisas são sequenciais e mostram fontes; as correspondências não são tratadas como prova de identidade.
- Acções Android suportadas continuam a exigir confirmação.
- Criados testes unitários para o planeador OSINT e actualizados os testes do motor e do router.
- Workflow de validação aponta para esta branch. Workflow de Release manual também foi corrigido para compilar esta branch, não a antiga.

## OSINT ainda pendente
- Carregamento de fotografias na conversa.
- Pesquisa reversa real por imagem/semelhança visual e consulta de EXIF com consentimento.
- Integrações oficiais ou autorizadas com APIs públicas de plataformas sociais.
- Cruzamento avançado de observações, gestão de evidências, exportação de relatórios e fontes com datas/confiança.
- Já existem consultas RDAP e DNS A/AAAA/MX/NS para domínios, registos públicos de certificados via Certificate Transparency e RDAP para endereços IP. A validação mais recente do GitHub Actions passou: Python, dependências Flutter, análise Dart e testes automáticos. Reputação de IP/domínio por fontes especializadas e relatórios exportáveis ainda estão pendentes.
- Nenhum acesso a perfis privados, bypass de login, reconhecimento facial de pessoas desconhecidas ou rastreamento de localização privada será implementado.

## IA própria e treino
- Existe uma base de preparação LoRA em `training/`, incluindo validação de consentimento, aprovação e proveniência.
- Nenhum modelo foi treinado ainda.
- O treino exige GPU externa; não será executado no Android com 4 GB de RAM.
- Foi acrescentado um servidor de inferência de referência em `server/`, compatível com Chat Completions e baseado no candidato Qwen2.5-0.5B-Instruct. Ainda não foi instalado, provisionado ou executado num servidor real; precisa de HTTPS, token forte e gateway de autenticação por utilizador antes de distribuição pública.
- O cliente Android aceita uma API compatível, mas isso não significa que o servidor já exista ou esteja online.

## Verificação
- A primeira execução do GitHub Actions confirmou `flutter analyze` sem problemas; um teste falhou por expectativa desactualizada e foi corrigido. A validação seguinte confirmou análise estática e testes automáticos com sucesso; os novos testes de IP e certificados estão a ser adicionados numa execução posterior.
- Não foi iniciada compilação APK Release.
- O workflow Release exige endpoint e token para impedir APK sem motor; a chave é embutida apenas para teste privado e o APK não pode ser distribuído publicamente. Para produção falta gateway com autenticação individual.
- A Release só deve ser iniciada depois de a validação ficar verde e de existir um endpoint de IA utilizável. Será produzida uma única APK Release, não uma Debug.

## Segurança e dados
- Histórico de conversas permanece em SQLite no armazenamento privado do dispositivo.
- A pesquisa Web recebe apenas a consulta OSINT/pesquisa, não o histórico completo.
- Chaves API não devem ser embutidas num APK distribuído publicamente; usar autenticação individual ou backend que proteja credenciais.
