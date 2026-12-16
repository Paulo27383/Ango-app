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

O script divide exemplos inteiros entre treino e validação, aplica a perda apenas aos tokens das respostas do assistente e mede ambas as perdas periodicamente. Cada divisão precisa de texto suficiente para formar janelas de contexto de 256 bytes. O script grava um checkpoint com a configuração, pesos, métricas e hash SHA-256 do dataset. Não versionar dados privados nem checkpoints no Git. Cada checkpoint exige benchmark linguístico, factual, segurança e revisão humana antes de utilização.

## Limitações

Não existe aprendizagem ilimitada, memória não é treino e pesquisa Web não altera pesos. Esta primeira rede é experimental, com contexto curto e sem conhecimento prévio. Um cérebro útil treinado do zero exigirá corpus licenciado grande, GPU, avaliação independente e várias iterações.
