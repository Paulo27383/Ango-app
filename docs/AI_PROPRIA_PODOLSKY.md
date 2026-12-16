# PODOLSKY AI — Plano de inteligência própria

## Objetivo
Construir uma assistente cuja identidade, dados de especialização, memória, avaliação e ciclos de melhoria sejam controlados pelo projeto PODOLSKY. A aplicação Android é o cliente; o treino não será executado no telefone de 4 GB de RAM.

## Princípios
- Não depender de uma API comercial como cérebro permanente.
- Usar um modelo de pesos abertos como ponto de partida, respeitando a licença e os termos do modelo escolhido.
- Manter os dados de treino, adaptadores, avaliações e versões sob controlo do projeto.
- Não afirmar que a IA aprendeu quando apenas consultou memória ou pesquisa.
- Nenhuma conversa será usada para treino sem consentimento explícito e opção de apagar/exportar.
- Nunca permitir que uma resposta ou memória altere diretamente os pesos do modelo sem validação.

## Componentes
1. **Modelo-base:** candidato principal Qwen/Qwen2.5-0.5B-Instruct para benchmark em português, pois declara suporte a mais de 29 idiomas incluindo português e licença Apache 2.0. SmolLM2-360M-Instruct permanece comparativo, mas declara foco primário em inglês. A escolha final depende de testes em português de Angola, qualidade, licença e memória. Fontes: https://huggingface.co/Qwen/Qwen2.5-0.5B-Instruct e https://huggingface.co/HuggingFaceTB/SmolLM2-360M-Instruct.
2. **Memória de conversa:** histórico local separado dos pesos do modelo. Memória recuperada é contexto, não aprendizagem dos parâmetros.
3. **Base de conhecimento:** documentos e fontes públicas com origem, data e licença registadas; pesquisa e recuperação podem atualizar o contexto sem retreinar o modelo.
4. **Dataset supervisionado:** exemplos aprovados em JSONL, com consentimento, origem, idioma e revisão.
5. **Treino:** começar com SFT/LoRA ou QLoRA em computador/ambiente com GPU adequado. O telemóvel Android não será usado para treinar.
6. **Avaliação:** conjunto fixo de testes em português antes e depois de cada treino; rejeitar versões que regredirem.
7. **Distribuição:** artefactos versionados e assinados; a aplicação só recebe uma versão validada.

## Ciclo de melhoria
1. Utilizador corrige ou avalia uma resposta.
2. A correção fica como sugestão, não como verdade automática.
3. Revisor valida precisão, privacidade, direitos de uso e segurança.
4. Exemplo aprovado entra no dataset de treino.
5. Treino cria um adaptador/novo checkpoint.
6. Avaliação compara com a versão anterior.
7. Só uma versão aprovada pode ser publicada.

## Limitações conhecidas
- Não existe aprendizagem ilimitada nem melhoria garantida.
- Um modelo pequeno pode ter raciocínio e conhecimento limitados.
- O treino exige dados de qualidade e capacidade computacional externa.
- Pesquisa na Web e memória não alteram por si só os pesos do modelo.
- O projeto ainda não tem endpoint de inferência nem infraestrutura de treino configurados.

## Estado inicial
- [x] Definir arquitetura e separar memória, recuperação e treino.
- [x] Definir formato de exemplos supervisionados.
- [x] Comparar documentalmente candidatos e selecionar Qwen2.5-0.5B-Instruct para benchmark inicial.
- [ ] Criar dataset inicial validado.
- [x] Criar pipeline inicial de treino LoRA com validação de consentimento.
- [x] Definir esquema de casos de avaliação; benchmark real ainda pendente.
- [ ] Exportar modelo/adaptador e testar inferência.
- [ ] Integrar serviço próprio com a aplicação Android.
- [ ] Remover definitivamente a instalação do modelo antigo e validar a aplicação.
- [ ] Gerar uma única versão Android Release após os testes.

## Segurança e privacidade
Nunca recolher credenciais, dados privados de terceiros, conversas de outras pessoas ou dados pessoais sensíveis para treino. Conteúdo público não é automaticamente livre de direitos de autor nem adequado para treino. Guardar origem e base legal de cada conjunto de dados.
