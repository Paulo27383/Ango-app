# PODOLSKY — Área de treino

Esta pasta prepara o projeto para treino supervisionado e avaliação. Não contém ainda pesos de modelo nem executa treino.

## Ambiente
O treino deve ocorrer num computador ou ambiente de GPU apropriado, não no Android com 4 GB de RAM. O projeto deve manter versões e dependências fixas para reproduzir cada execução.

## Primeiro ciclo recomendado
1. Reunir exemplos próprios e licenciados em português.
2. Rever cada exemplo manualmente.
3. Dividir em treino, validação e teste sem duplicação entre conjuntos.
4. Avaliar o modelo-base antes do treino.
5. Executar SFT/LoRA num ambiente compatível.
6. Comparar o resultado com a linha de base.
7. Publicar apenas se melhorar sem regressões relevantes.

## Formato
Um exemplo por linha em JSONL, conforme `schemas/sft-example.schema.json`. Não incluir dados pessoais ou conversas sem consentimento.

## Candidato inicial
SmolLM2-360M-Instruct é apenas um candidato de experiência. Antes de fixar o modelo, verificar desempenho real em português, compatibilidade de ferramentas, licença e requisitos de inferência. O nome do candidato não significa que já esteja treinado para a PODOLSKY.

## Não fazer
- Não treinar automaticamente com todas as conversas.
- Não tratar resultados de pesquisa como factos verificados sem revisão.
- Não substituir os pesos da versão estável sem avaliação.
- Não guardar chaves de API ou segredos neste repositório.
