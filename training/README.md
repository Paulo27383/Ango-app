# PODOLSKY — Treino do cérebro próprio

O projeto já não usa modelos-base nem fine-tuning/LoRA. O pipeline ativo inicializa um decoder Transformer próprio com pesos aleatórios e aprende a prever bytes das respostas do assistente. O texto do utilizador é contexto, não alvo direto da perda.

## Requisitos

```bash
python -m pip install -r requirements.txt
```

O treino é para computador/ambiente GPU quando disponível; nunca é executado no Android. CPU serve para testes pequenos, mas o treino real pode ser lento.

## Dataset

Um exemplo por linha JSONL conforme `schemas/sft-example.schema.json`. Só exemplos com `review_status=approved`, `consent=true`, origem e idioma são aceites. Não ingerir conversas automaticamente nem dados pessoais de terceiros. O mínimo de 10 linhas serve apenas para validar o pipeline, não para produzir um modelo útil.

## Treino do zero

```bash
python train_from_scratch.py --dataset caminho/approved.jsonl --output artifacts/podolsky-scratch.pt --steps 1000 --device auto
```

O script divide exemplos inteiros entre treino e validação, aplica a perda apenas aos tokens das respostas do assistente e mede ambas as perdas periodicamente. Também guarda o estado com melhor perda de validação e interrompe o treino após várias avaliações sem melhoria (`--patience`, `--min-delta`), reduzindo o risco de guardar apenas o último estado já sobreajustado. A geração aceita temperatura, `top_k` e penalização de repetição, com limites validados para evitar configurações inválidas; estes controlos regulam a amostragem, mas não substituem treino nem garantem respostas corretas. Cada divisão precisa de texto suficiente para formar janelas de contexto de 256 bytes. O script grava um checkpoint com a configuração, pesos, métricas e hash SHA-256 do dataset. Não versionar dados privados nem checkpoints no Git. Cada checkpoint exige benchmark linguístico, factual, segurança e revisão humana antes de utilização.

## Revisão independente do primeiro relatório

O relatório de avaliação inclui o hash SHA-256 do checkpoint e metadados básicos de proveniência (número de exemplos, semente e melhor passo). Usar `evaluation/REVIEW-GUIDE.md` para rever manualmente cada resposta. A validação automática verifica integridade e presença dos casos, não a qualidade semântica das respostas. Os desafios composicionais ficam fora do treino e não devem ser usados para ajustar esta experiência.

## Limitações

Não existe aprendizagem ilimitada, memória não é treino e pesquisa Web não altera pesos. Esta primeira rede é experimental, com contexto curto e sem conhecimento prévio. Um cérebro útil treinado do zero exigirá corpus licenciado grande, GPU, avaliação independente e várias iterações.

## Primeiro conjunto de aprendizagem (pt-AO)

O ficheiro `data/seed_pt_ao.jsonl` contém 20 exemplos originais e curtos, escritos para iniciar a validação do formato em português de Angola. A licença declarada é CC0-1.0 para este conteúdo original do projeto. Antes de qualquer treino, confirma a origem e a revisão de cada exemplo.

Este conjunto é apenas uma semente de teste: **não tem dimensão nem diversidade para treinar uma assistente útil**. Não executar um treino de produção com estes 20 exemplos, porque o resultado tenderia a decorar as respostas. Aumentar o corpus com milhares/milhões de exemplos de qualidade, diversos e legalmente utilizáveis, e manter um benchmark separado que nunca entra no treino.

Para validar apenas o formato e o pipeline, usar o conjunto de semente num ambiente de teste. Um checkpoint resultante não deve ser ligado ao backend nem distribuído.

## Expansão curricular pt-AO — 1.000 exemplos

O ficheiro `data/curriculum_pt_ao_v2_1000.jsonl` acrescenta 1.000 registos originais em português, cobrindo 40 conceitos de programação, redes, cibersegurança, OSINT, bases de dados, Android e fundamentos de sistemas. Para cada conceito há perguntas em cinco ângulos (definição, finalidade, exemplo, cuidados e resumo), com formulações variadas.

**Nota de qualidade:** os 1.000 registos são exemplos de pergunta/resposta e não 1.000 factos independentes; algumas respostas são intencionalmente repetidas entre formulações do mesmo conceito. Por isso, este ficheiro serve para ampliar cobertura de instruções e testar o formato, não como benchmark independente nem como prova de conhecimento. Antes de um treino sério, deduplicar/agrupá-los por conceito, separar avaliação por conceito para evitar fuga entre treino e validação, rever tecnicamente as respostas e acrescentar material mais profundo e diversificado. Não declarar que o modelo aprendeu estes conteúdos até existir treino real e avaliação de um checkpoint.

### Separação de treino e validação

O treino separa os exemplos por `metadata.topic`: um assunto inteiro fica apenas no treino ou apenas na validação. Isto reduz a fuga de perguntas quase iguais entre as duas partes do corpus. Se todos os exemplos tiverem o mesmo assunto, o treino interrompe-se em vez de produzir uma avaliação enganadora. Os tópicos usados em cada divisão ficam registados nos metadados do checkpoint.
