# PODOLSKY AI — estado de implementação

## Implementado nesta branch
- UI Flutter escura com ondas animadas, texto, entrada de voz, TTS e histórico SQLite.
- Removido o carregador, instalador, dependência e metadados do modelo GGUF local. A aplicação já não tenta descarregar 219 MB nem inicializar llama.cpp.
- Criado provider remoto compatível com OpenAI Chat Completions. O endpoint, modelo e token são injectados com `--dart-define`; não existe chave de servidor guardada no repositório.
- Mensagens normais seguem para o motor remoto configurado. Perguntas de actualidade podem passar pela pesquisa Web; se o servidor remoto não estiver configurado, a app apresenta os resultados públicos sem síntese.
- Pesquisa pública via DuckDuckGo HTML com fontes clicáveis.
- Primeira camada OSINT integrada na conversa: comandos para pesquisa pública de nomes de utilizador, domínios e descrições de elementos visuais. As pesquisas são sequenciais e mostram fontes; as correspondências não são tratadas como prova de identidade.
- Acções Android suportadas continuam a exigir confirmação.
- Criados testes unitários para o planeador OSINT e actualizados os testes do motor e do router.
- Workflow de validação aponta para esta branch. Workflow de Release manual também foi corrigido para compilar esta branch, não a antiga.

## OSINT ainda pendente
- Carregamento de fotografias na conversa.
- Pesquisa reversa real por imagem/semelhança visual e consulta de EXIF com consentimento.
- Integrações oficiais ou autorizadas com APIs públicas de plataformas sociais.
- Cruzamento avançado de observações, gestão de evidências, exportação de relatórios e fontes com datas/confiança.
- Módulos técnicos dedicados para DNS, RDAP/WHOIS, certificados e reputação de IP/domínio.
- Nenhum acesso a perfis privados, bypass de login, reconhecimento facial de pessoas desconhecidas ou rastreamento de localização privada será implementado.

## IA própria e treino
- Existe uma base de preparação LoRA em `training/`, incluindo validação de consentimento, aprovação e proveniência.
- Nenhum modelo foi treinado ainda.
- O treino exige GPU externa; não será executado no Android com 4 GB de RAM.
- Ainda falta provisionar e executar o servidor próprio de inferência, escolher o modelo final após benchmark em português e configurar o endpoint de produção.
- O cliente Android aceita uma API compatível, mas isso não significa que o servidor já exista ou esteja online.

## Verificação
- O GitHub Actions de validação foi iniciado automaticamente após os commits desta branch.
- Até à última consulta, os workflows estavam em execução; análise, testes e resultado final ainda não confirmados.
- Não foi iniciada compilação APK Release.
- A Release só deve ser iniciada depois de a validação ficar verde e de existir um endpoint de IA utilizável. Será produzida uma única APK Release, não uma Debug.

## Segurança e dados
- Histórico de conversas permanece em SQLite no armazenamento privado do dispositivo.
- A pesquisa Web recebe apenas a consulta OSINT/pesquisa, não o histórico completo.
- Chaves API não devem ser embutidas num APK distribuído publicamente; usar autenticação individual ou backend que proteja credenciais.
