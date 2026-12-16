# PODOLSKY — decisão sobre modelos

A decisão atual é **não utilizar nenhum modelo pré-existente**. Qwen, SmolLM e quaisquer checkpoints externos estão fora da arquitetura do cérebro PODOLSKY.

O projeto implementa o seu próprio decoder Transformer e inicializa todos os pesos aleatoriamente. O ficheiro `training/train_from_scratch.py` é o único pipeline de treino ativo. O antigo caminho de seleção de modelos e LoRA foi retirado.

Esta decisão implica começar sem conhecimento linguístico prévio. Será necessário recolher dados autorizados, treinar em GPU e avaliar cuidadosamente antes de esperar respostas úteis. Não há pesos treinados nesta fase.
