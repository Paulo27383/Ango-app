# PODOLSKY — Área de treino

O treino ocorre num computador/ambiente GPU, nunca no Android com 4 GB RAM. O candidato inicial para benchmark é `Qwen/Qwen2.5-0.5B-Instruct`, cuja ficha declara suporte multilingue incluindo português e licença Apache 2.0. SmolLM2-360M-Instruct fica como comparação, pois a ficha declara foco primário em inglês.

## Dados
Um exemplo por linha JSONL conforme `schemas/sft-example.schema.json`. Só exemplos com `review_status=approved`, `consent=true`, origem e idioma podem treinar. Não ingerir conversas automaticamente nem dados pessoais de terceiros.

## Treino inicial
Instalar `requirements.txt`; preparar pelo menos 10 exemplos aprovados; executar `python scripts/train_lora.py --dataset approved.jsonl --output-dir artifacts/podolsky-lora`. O script cria um adaptador candidato; não o publique sem benchmark e revisão humana.

Não há pesos treinados nem serviço de inferência configurado neste momento.
