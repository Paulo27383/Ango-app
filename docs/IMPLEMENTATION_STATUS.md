# PODOLSKY AI — estado de implementação

## Integrado na branch feature/local-model-engine
- Interface Flutter escura e minimalista com ondas animadas e conversa.
- Motor de chat ligado ao provider local e ao provider de pesquisa Web.
- SmolLM2 360M Instruct Q2_K (~219 MB), com instalação manual, validação GGUF e SHA-256.
- Transferência do modelo bloqueada sem Wi-Fi detetado; a ligação é novamente verificada durante a transferência e o ficheiro parcial é descartado se o Wi-Fi cair.
- Pesquisa pública via DuckDuckGo HTML; apenas a pergunta atual é enviada. Mensagens comuns não são enviadas online automaticamente.
- URLs de fontes mostrados na conversa e abertos no navegador quando o utilizador toca.
- Memória local SQLite: guarda mensagens, datas e fontes no armazenamento privado da aplicação; o modelo local recebe até seis mensagens recentes como contexto, mas a pesquisa Web recebe apenas a pergunta atual. Não existe sincronização cloud. Existe opção para apagar o histórico.
- Entrada de voz através do reconhecedor de voz do Android; a transcrição preenche o campo para o utilizador rever e enviar.
- Saída de voz através do motor TTS instalado no dispositivo.
- Agente Android inicial com propostas limitadas para marcador telefónico, SMS, email, mapas e sites. Todas exigem confirmação; a app não faz chamadas nem envia mensagens automaticamente.
- Definições discretas para instalação do modelo e gestão da memória.

## Limitações e trabalho pendente
- O reconhecimento de voz usa o serviço de reconhecimento disponibilizado pelo Android e pode depender de Internet, idioma instalado e definições do telefone. Não é garantidamente offline.
- A síntese de voz depende de um motor/voz português instalado no Android; por segurança, o botão de leitura também exige Wi-Fi para evitar que um motor de voz descarregue dados móveis.
- O agente ainda não abre arbitrariamente aplicações instaladas, não executa tarefas em segundo plano e não controla o telefone por acessibilidade. Só propõe as ações explicitamente suportadas no código.
- A pesquisa Web só é executada em Wi-Fi; sem Wi-Fi é bloqueada para evitar dados móveis. Depende da página HTML pública do DuckDuckGo; bloqueios, CAPTCHA ou alterações de HTML podem interrompê-la.
- A memória SQLite guarda o histórico em texto no armazenamento privado da aplicação; ainda não existe encriptação própria nem pesquisa semântica.
- A deteção de Wi-Fi protege a transferência do modelo, mas não garante Internet funcional. A pesquisa Web pode consumir dados móveis quando o utilizador pede explicitamente uma pesquisa.
- Ainda falta validar a compatibilidade do plugin llama.cpp, o modelo e o desempenho no telefone real.
- Ainda não foram executados flutter pub get, flutter analyze, flutter test ou build Android nesta branch.

## Modelo local
- SmolLM2 360M Instruct Q2_K, aproximadamente 219 MB.
- Q2_K reduz o tamanho, mas perde qualidade face a quantizações maiores.
- SHA-256 fixado a partir dos metadados do ficheiro no Hugging Face.
- Nenhum download foi iniciado no telefone.

## Regra de dados e Release
- Nunca descarregar o modelo automaticamente.
- Nunca enviar mensagens comuns para a Internet em segundo plano.
- Voz pode usar serviços externos do sistema Android; a app avisa o utilizador nas definições.
- Não executar GitHub Actions nem gerar APK até concluir a implementação e obter análise/testes aprovados.
- A compilação final será uma única APK Release, sem APK Debug ou builds intermédios para instalar.
