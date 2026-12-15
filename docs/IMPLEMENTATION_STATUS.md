# PODOLSKY AI — implementação

## Já preparado
- Projeto Flutter/Dart e identidade visual escura.
- Animação de ondas concêntricas com estados visuais.
- Pipeline Android Release manual no GitHub Actions (não executar antes da conclusão).
- Roteador inicial que escolhe processamento local ou pesquisa Web para perguntas que exigem atualidade.
- Regra de minimização: a pesquisa recebe apenas a pergunta atual, não o histórico completo nem a memória.
- Manifesto tipado do modelo local SmolLM2 360M Instruct Q4_K_M (GGUF), com tamanho aproximado de 271 MB.

## Ainda não funcional / por implementar
- Motor de inferência llama.cpp integrado no Android.
- Descarregamento real, validação de integridade, pausa/retoma e remoção do modelo.
- Pesquisa Web real, com fontes e tratamento de falhas.
- Reconhecimento e síntese de voz.
- Memória local SQLite.
- Agente Android Kotlin com permissões explícitas e confirmação para ações sensíveis.
- Interface de conversa com respostas reais e estados ligados aos serviços.

## Regra de release
Não iniciar GitHub Actions nem gerar APK até que os módulos acima estejam implementados e os testes/análise estejam aprovados.
