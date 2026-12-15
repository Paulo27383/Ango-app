# PODOLSKY AI — implementação

## Preparado no repositório
- Projeto Flutter/Dart e identidade visual escura.
- Animação de ondas concêntricas com estados visuais.
- Pipeline Android Release manual no GitHub Actions (não executar antes da conclusão).
- Roteador inicial que escolhe processamento local ou pesquisa Web para perguntas que exigem atualidade.
- Regra de minimização: a pesquisa recebe apenas a pergunta atual, não o histórico completo nem a memória.
- Serviço de inferência Android com llama.cpp, geração em fluxo e configuração conservadora de CPU.
- Instalador sob pedido para modelo GGUF, com ficheiro temporário, validação do cabeçalho GGUF e verificação de tamanho mínimo.
- Modelo selecionado: SmolLM2 360M Instruct Q2_K, cerca de 219 MB. É a menor quantização escolhida, com perda de qualidade face a Q4.

## Ainda não funcional / por implementar
- Ligar o instalador e o serviço local à interface e ao motor principal.
- Verificação criptográfica SHA-256 do modelo antes de o marcar como instalado.
- Controlar o consumo de dados: pedir confirmação explícita e avisar sobre o tamanho antes de qualquer download; nunca iniciar download automaticamente.
- Pesquisa Web real, com fontes e tratamento de falhas.
- Reconhecimento e síntese de voz.
- Memória local SQLite.
- Agente Android Kotlin com permissões explícitas e confirmação para ações sensíveis.
- Compatibilidade real no aparelho alvo e testes de integração em Android.

## Restrições para o aparelho
- Inferência configurada inicialmente em CPU, 2 threads e contexto de 1024 tokens para reduzir pressão de memória.
- O plugin requer Android API 26+ e NDK r27+.
- O modelo Q2_K tem menor tamanho, mas também menor qualidade. A velocidade e a estabilidade dependem do processador e da RAM livre.

## Regra de release
Não iniciar GitHub Actions nem gerar APK até que os módulos acima estejam implementados e os testes/análise estejam aprovados.
