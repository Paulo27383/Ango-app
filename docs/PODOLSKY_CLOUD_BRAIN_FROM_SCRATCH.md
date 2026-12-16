# PODOLSKY — Cérebro neural próprio na nuvem

## Decisão de arquitetura
A partir desta fase, PODOLSKY não usa Qwen, SmolLM, Transformers/Hugging Face, APIs comerciais de IA ou pesos pré-treinados como cérebro. O Android é apenas o cliente; a inferência e o treino pertencem ao backend na nuvem.

## O que foi criado
- Tokenizador UTF-8 byte-level, sem vocabulário descarregado.
- Decoder Transformer causal compacto, escrito em PyTorch e inicializado aleatoriamente.
- Pipeline de treino do zero com AdamW e previsão do próximo token.
- Validação que exige pelo menos 10 exemplos aprovados, consentimento explícito, origem e idioma.
- Backend preparado para carregar apenas um checkpoint PODOLSKY local fornecido pelo próprio pipeline; não descarrega modelos.

## Limites honestos
Esta primeira arquitetura é um protótipo de investigação, não uma IA conversacional competente. Pesos aleatórios produzem texto sem sentido até receberem treino substancial. Dez exemplos são apenas um mínimo para validar o formato do dataset, não quantidade suficiente para ensinar uma língua ou produzir raciocínio. Byte-level é simples e inclusivo para português, mas menos eficiente do que um tokenizer treinado.

Treinar um modelo útil do zero exige muito texto com direitos de utilização, limpeza, avaliação, GPU e tempo. O pipeline atual usa um único corpus concatenado e janelas aleatórias; não é ainda um sistema de treino distribuído, nem prova de aprendizagem contínua. Memória, pesquisa Web e OSINT serão módulos separados: consultar informação não altera os pesos.

## Execução de treino (ambiente privado com PyTorch)

```bash
python -m pip install -r training/requirements.txt
python training/train_from_scratch.py --dataset caminho/approved.jsonl --output artifacts/podolsky-scratch.pt --steps 1000 --device auto
```

Não colocar datasets privados, checkpoints, chaves ou dados pessoais no Git. O checkpoint deve ser avaliado antes de ser montado no servidor. Não foi criado nem iniciado qualquer serviço pago ou público.

## Próximas etapas
1. Testar arquitetura, tokenizer, validação de dados e checkpoint em CI.
2. Criar corpus autorizado em português (incluindo português de Angola) e conjunto de avaliação separado.
3. Melhorar tokenizer, batching, validação e métricas de treino.
4. Treinar em GPU privada gratuita/disponível apenas quando houver recursos e dataset suficientes.
5. Fazer benchmark factual, linguístico, segurança e regressão; só então ligar a inferência ao Android.
