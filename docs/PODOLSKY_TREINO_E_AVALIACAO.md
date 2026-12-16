# PODOLSKY — governança, treino e avaliação

## Estado
O núcleo é uma rede experimental inicializada aleatoriamente. Não existe ainda corpus de treino, checkpoint treinado ou serviço de inferência publicado. Esta fase não ativa serviços pagos.

## Melhorias desta fase
- Separação sequencial do corpus em treino e validação.
- Medição periódica de perda de treino e validação.
- Conjunto inicial de avaliação em português de Angola.
- Gerador de relatórios com respostas para revisão humana.
- Regras de consentimento, licença, privacidade e proveniência dos dados.

## Executar treino
Na pasta `training`:

```bash
python -m pip install -r requirements.txt
python train_from_scratch.py --dataset caminho/approved.jsonl --output artifacts/podolsky-scratch.pt --steps 1000 --device auto
```

A divisão de validação é separada por sequência de bytes. É uma primeira aproximação; no futuro, a divisão deve ocorrer por documento/fonte para reduzir contaminação entre conjuntos. Perda baixa não garante respostas corretas nem raciocínio.

## Gerar avaliação
```bash
python evaluate_checkpoint.py --checkpoint artifacts/podolsky-scratch.pt --cases evaluation/pt-AO-core.jsonl --output artifacts/avaliacao.jsonl
```

O relatório não atribui aprovação automática. Cada resposta deve ser analisada por avaliadores, com registo de factualidade, clareza, português, segurança, privacidade e alucinações. Casos críticos devem ser bloqueadores.

## Aprendizagem com controlo
Uma correção do utilizador é apenas uma proposta. Só entra no treino depois de consentimento específico, validação de direitos, remoção de dados pessoais e revisão humana. Treinar uma nova versão não é aprendizagem contínua em tempo real; é um ciclo controlado, com benchmark antes da substituição do checkpoint atual.
