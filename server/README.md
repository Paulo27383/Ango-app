# PODOLSKY — API do cérebro na nuvem

## Estado nesta fase

A etapa de treino do Transformer foi saltada, conforme decisão do projecto. O modelo experimental de pesos aleatórios não é usado para responder a mensagens.

- API FastAPI: implementada como base.
- Interface neutra de fornecedor: criada em `app/brain_provider.py`.
- Fornecedor de inferência: desativado por defeito; nenhum fornecedor externo está configurado.
- Sessões: emite identificadores opacos, sem guardar conversas no servidor.
- Memória: apenas contrato de dados com consentimento e expiração; não existe base de dados nem gravação activa.
- Serviço público, alojamento pago, publicação ou billing: não configurados nem iniciados.

## Endpoints

- `GET /health`: separa estado da API e estado do cérebro.
- `POST /v1/sessions`: cria um identificador temporário; não persiste mensagens.
- `POST /v1/chat/completions`: exige Bearer authentication e responde 503 enquanto não houver um fornecedor real aprovado.
- `POST /v1/osint/reverse-image`: requer consentimento explícito e credenciais Google Cloud Vision; continua desactivado se o fornecedor não estiver configurado.

A API estar online não significa que o cérebro esteja pronto. O endpoint de chat não deve inventar respostas nem usar os pesos aleatórios do Transformer.

## Segurança e memória

A memória definida em `app/memory.py` exige consentimento explícito, origem e prazo de expiração posterior à criação. É apenas um esquema validável, não uma funcionalidade de armazenamento.

Antes de activar memória real, implementar autenticação individual, isolamento por utilizador, exportação, eliminação, retenção limitada e testes de acesso. Não armazenar imagens brutas, palavras-passe, tokens ou identificadores sensíveis.

Os IDs de sessão são temporários e gerados no servidor; o servidor não associa a eles o conteúdo da conversa.

## Próxima activação

A escolha e activação de um fornecedor de inferência exige decisão separada, análise de custos, política de privacidade e autorização explícita. Não há serviços externos activos nesta fase.

## Verificação local

Na raiz do repositório:

```bash
python3 -m py_compile server/app/main.py server/app/brain_provider.py server/app/sessions.py server/app/memory.py
python3 -m pip install pytest
PYTHONPATH=server python3 -m pytest -q server/tests
```
