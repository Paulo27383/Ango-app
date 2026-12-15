# PODOLSKY AI — estado de implementação

## Integrado na branch feature/local-model-engine
- Interface Flutter escura e minimalista com ondas animadas e conversa.
- Motor de chat ligado ao provider local e ao provider de pesquisa Web.
- SmolLM2 360M Instruct Q2_K (~219 MB), com instalação manual, validação GGUF e SHA-256.
- Pesquisa pública via DuckDuckGo HTML por Wi-Fi ou dados móveis. Apenas a pergunta de pesquisa é enviada; mensagens comuns não são enviadas online automaticamente. Quando o modelo local está carregado, resume os resultados localmente e mantém os links originais; sem modelo local, apresenta os resultados brutos.
- A pesquisa verifica a conectividade durante a transferência e interrompe o pedido se perder Wi-Fi/dados móveis.
- Instalação do modelo: Wi-Fi permitido; dados móveis apenas após uma confirmação adicional que informa o consumo aproximado de 219 MB. A transferência interrompe-se se a ligação permitida cair ou mudar para dados móveis sem autorização.
- URLs de fontes mostrados na conversa e abertos no navegador quando o utilizador toca.
- Memória local SQLite: guarda mensagens, datas e fontes no armazenamento privado da aplicação; o modelo local recebe até seis mensagens recentes como contexto, mas a pesquisa Web recebe apenas a pergunta atual. O Android Auto Backup é desativado no manifesto para evitar cópia automática do histórico/modelo. Existe opção para apagar o histórico.
- Entrada de voz através do reconhecedor de voz do Android; a transcrição preenche o campo para o utilizador rever e enviar. A voz pode usar Wi-Fi ou dados móveis.
- Saída de voz através do motor TTS instalado no dispositivo, com suporte à conectividade Wi-Fi ou móvel quando o motor precisar de rede.
- Agente Android inicial com propostas limitadas para marcador telefónico, SMS, email, mapas e sites. Todas exigem confirmação; a app não faz chamadas nem envia mensagens automaticamente.
- Definições discretas para instalação do modelo e gestão da memória.

## Limitações e trabalho pendente
- A deteção de conectividade identifica transporte Wi-Fi/móvel, mas não garante que a Internet esteja realmente acessível ou que o pacote de dados tenha saldo.
- O reconhecimento de voz usa o serviço de reconhecimento disponibilizado pelo Android, procura automaticamente um idioma português instalado e pode depender de Internet, idioma instalado e definições do telefone. Não é garantidamente offline.
- A síntese de voz não exige ligação na app; depende de uma voz portuguesa instalada e pode ser offline ou online conforme o motor Android. O reconhecimento de voz também pode funcionar offline se houver pacote de idioma, mas o serviço Android pode enviar áudio para reconhecimento remoto e consumir dados.
- O agente ainda não abre arbitrariamente aplicações instaladas, não executa tarefas em segundo plano e não controla o telefone por acessibilidade. Só propõe as ações explicitamente suportadas no código.
- A pesquisa Web depende da página HTML pública do DuckDuckGo; bloqueios, CAPTCHA ou alterações de HTML podem interrompê-la.
- A memória SQLite guarda o histórico em texto no armazenamento privado da aplicação; ainda não existe encriptação própria nem pesquisa semântica.
- Ainda falta validar a compatibilidade do plugin llama.cpp, o modelo e o desempenho no telefone real.
- `connectivity_plus` foi fixado em 6.1.5 para evitar a exigência de AGP 8.12.1/Gradle 8.13 da linha 7.x; mantém a API de estados Wi-Fi/móvel usada pela app.
- Ainda não foram executados flutter pub get, flutter analyze, flutter test ou build Android nesta branch. Foi criado um workflow manual separado de validação (`flutter-validation.yml`) que executa apenas pub get/analyze/test e nunca gera APK.

## Modelo local
- SmolLM2 360M Instruct Q2_K, aproximadamente 219 MB.
- Q2_K reduz o tamanho, mas perde qualidade face a quantizações maiores.
- SHA-256 fixado a partir dos metadados do ficheiro no Hugging Face.
- Nenhum download foi iniciado no telefone.

## Regra de dados e Release
- Nunca descarregar o modelo automaticamente.
- Nunca enviar mensagens comuns para a Internet em segundo plano.
- Pesquisa Web e voz podem usar Wi-Fi ou dados móveis.
- Downloads grandes do modelo exigem confirmação explícita quando usam dados móveis.
- Não executar GitHub Actions nem gerar APK até concluir a implementação e obter análise/testes aprovados.
- A compilação final será uma única APK Release, sem APK Debug ou builds intermédios para instalar.
