# PODOLSKY AI — Inteligência própria

## Objetivo
Construir uma assistente cuja arquitetura neural, dados, memória, avaliação e ciclos de melhoria sejam controlados pelo projeto PODOLSKY. A aplicação Android é o cliente; o cérebro e o treino ficam na nuvem. Não instalar modelos no telefone.

## Decisão atual
- Não utilizar Qwen, SmolLM, modelos pré-treinados, APIs comerciais de IA ou pesos de terceiros como cérebro.
- Criar arquitetura neural própria, inicializada aleatoriamente.
- Separar pesos do modelo, memória de conversação, base de conhecimento, pesquisa Web e OSINT.
- Não afirmar que a IA aprendeu quando apenas consultou memória ou pesquisa.
- Nenhuma conversa será usada para treino sem consentimento explícito e revisão.
- Nunca permitir que uma resposta altere diretamente os pesos sem validação e avaliação.

## Componentes
1. **Núcleo neural:** decoder Transformer byte-level escrito em PyTorch, com embeddings, atenção causal, blocos feed-forward e previsão do próximo token. É um protótipo experimental.
2. **Tokenizador:** UTF-8 byte-level, sem vocabulário descarregado. Simples e compatível com português, mas pouco eficiente.
3. **Memória:** histórico/contexto separado dos parâmetros neurais.
4. **Base de conhecimento:** documentos e fontes com origem, data e direitos de utilização registados.
5. **Dataset supervisionado:** JSONL com consentimento, origem, idioma e revisão humana.
6. **Treino:** inicialização aleatória e treino do zero num computador/ambiente GPU; nunca no Android.
7. **Avaliação:** conjunto fixo em português, incluindo português de Angola; rejeitar checkpoints com regressões.
8. **Distribuição:** só disponibilizar versões avaliadas e aprovadas.

## Ciclo de melhoria
1. Utilizador corrige ou avalia uma resposta.
2. A correção fica como sugestão, não como verdade automática.
3. Revisor valida precisão, privacidade, direitos de uso e segurança.
4. Exemplo aprovado entra no dataset.
5. Treino cria novo checkpoint a partir de inicialização/versão definida.
6. Avaliação compara com a versão anterior.
7. Só uma versão aprovada pode ser utilizada.

## Limitações
- Não existe aprendizagem ilimitada nem melhoria garantida.
- Pesos aleatórios não produzem respostas úteis antes de treino substancial.
- O protótipo byte-level tem contexto curto e não possui conhecimento prévio.
- O pipeline atual é experimental; não é treino distribuído nem aprendizagem contínua.
- Treino útil do zero exige grandes volumes de dados legais, GPU, tempo e avaliação.
- Pesquisa Web e memória não alteram por si só os pesos do modelo.

## Estado
- [x] Arquitetura neural experimental própria.
- [x] Tokenizador UTF-8 byte-level.
- [x] Pipeline inicial de treino do zero com consentimento e revisão.
- [x] Backend sem descarregamento de modelos pré-treinados.
- [ ] Criar corpus autorizado em português de Angola.
- [ ] Construir conjunto de avaliação independente.
- [ ] Executar treino e benchmark em GPU disponível sem custo.
- [ ] Melhorar contexto, tokenizer, batching e métricas.
- [ ] Integrar inferência validada com Android.
- [ ] Gerar APK Release apenas após testes.

## Privacidade e direitos
Não recolher credenciais, dados privados de terceiros, conversas de outras pessoas ou dados pessoais sensíveis para treino. Conteúdo público não é automaticamente livre de direitos de autor. Guardar origem e base legal de cada conjunto de dados.
