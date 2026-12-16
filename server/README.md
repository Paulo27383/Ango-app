# PODOLSKY — servidor do cérebro neural próprio

O backend agora contém um decoder Transformer byte-level desenvolvido no projeto e inicializado com pesos aleatórios. Não descarrega nem carrega Qwen, SmolLM, Transformers/Hugging Face ou outro checkpoint pré-treinado. O Android é apenas o cliente; o treino e a inferência destinam-se a um computador/servidor.

## Estado atual

- Arquitetura neural experimental: criada.
- Tokenizador UTF-8 byte-level: criado.
- Pipeline de treino do zero: criado; exige pelo menos 10 exemplos aprovados com consentimento, origem e idioma.
- Pesos treinados: ainda não existem.
- Servidor público ou serviço pago: não configurado nem iniciado.

Sem um checkpoint treinado, `GET /health` informa `brain_not_trained` e o endpoint de chat responde HTTP 503. Isto é intencional: o servidor não finge que pesos aleatórios já constituem uma IA útil.

## Treinar num ambiente privado

Na raiz do repositório:

```bash
python -m pip install -r training/requirements.txt
python training/train_from_scratch.py --dataset caminho/approved.jsonl --output artifacts/podolsky-scratch.pt --steps 1000 --device auto
```

O dataset deve seguir `training/schemas/sft-example.schema.json`; cada linha precisa de `review_status=approved`, `consent=true`, `source`, `language` e terminar com uma mensagem do assistente. Não enviar conversas privadas automaticamente para treino. Não guardar dataset ou checkpoint no Git.

## Executar o backend (apenas depois de treinar)

1. Preparar um checkpoint validado em `server/artifacts/podolsky-scratch.pt`.
2. Definir `PODOLSKY_API_TOKEN` no ambiente do servidor.
3. Definir `PODOLSKY_CHECKPOINT=/app/artifacts/podolsky-scratch.pt`.
4. Executar Docker Compose. A porta continua limitada a loopback; não publicar sem TLS, autenticação por utilizador, quotas e política de privacidade.

O backend carrega apenas checkpoints no formato `podolsky-scratch-v1` cuja metadata confirma inicialização aleatória e ausência de pesos pré-treinados.

## API

- `GET /health`
- `POST /v1/chat/completions` com Bearer authentication.
- `POST /v1/osint/reverse-image` com consentimento explícito. Este endpoint continua dependente do Google Cloud Vision e da respetiva configuração/billing; não está ativado nesta fase.

## Limitações

Este é um protótipo de investigação, não uma IA conversacional competente. Dez exemplos apenas validam o formato; não ensinam linguagem ou raciocínio. Treinar um modelo útil do zero exige muito texto licenciado, GPU, avaliação e iteração. Não há aprendizagem ilimitada ou melhoria automática garantida. Memória, pesquisa Web e OSINT serão componentes separados e não alteram por si só os pesos.

## Verificação

```bash
python3 -m py_compile server/app/main.py server/app/brain/model.py training/train_from_scratch.py
PYTHONPATH=server python3 -m pytest -q server/tests
```
