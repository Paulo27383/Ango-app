# PODOLSKY AI — estado de implementação

## Implementado na branch feature/local-model-engine
- Interface Flutter escura e minimalista, com ondas animadas e campo de conversa.
- Envio de texto ligado ao motor de conversação; as respostas são apresentadas no ecrã.
- Motor local Android com llama.cpp, geração em fluxo e configuração conservadora: CPU, 2 threads e contexto de 1024 tokens.
- Instalador manual do SmolLM2 360M Instruct Q2_K (~219 MB), com ficheiro temporário, validação GGUF e verificação SHA-256 antes de aceitar o modelo.
- Confirmação explícita antes do download, com aviso de tamanho e recomendação de usar Wi-Fi.
- Pesquisa Web pública via DuckDuckGo HTML para perguntas que pedem informação atual ou pesquisa online.
- A pesquisa recebe apenas a pergunta atual. Mensagens normais não são enviadas para a Internet automaticamente.
- Definições discretas para estado e instalação do modelo.
- Pipeline Android Release manual, reservado para a compilação final.

## Ainda por implementar ou validar
- Reconhecimento de voz e síntese de voz.
- Memória local persistente (SQLite) e gestão de contexto de conversa.
- Agente Android nativo, com permissões explícitas e confirmação antes de ações sensíveis.
- Mostrar links das fontes da pesquisa como elementos clicáveis no chat.
- Deteção técnica de Wi-Fi; neste momento o utilizador confirma manualmente que está em Wi-Fi antes de iniciar o download.
- Tratamento robusto de bloqueios, CAPTCHA ou alterações no HTML do motor público de pesquisa.
- Verificação de compatibilidade real do plugin llama.cpp e do modelo no telefone de destino.
- Executar flutter pub get, flutter analyze e flutter test num ambiente Flutter; ainda não executados nesta branch.

## Modelo local
- SmolLM2 360M Instruct Q2_K, aproximadamente 219 MB.
- Q2_K reduz o tamanho, mas perde qualidade de resposta face a quantizações maiores.
- SHA-256 fixado a partir dos metadados do ficheiro no Hugging Face.
- Nenhum download foi iniciado no telefone.

## Regra de dados e release
- Nunca descarregar o modelo automaticamente.
- Nunca enviar perguntas comuns à Internet em segundo plano.
- Não executar GitHub Actions nem gerar APK até concluir os módulos e obter análise/testes aprovados.
- A compilação final será uma única Release APK; não gerar Debug nem builds intermédios para instalação.
