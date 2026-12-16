# PODOLSKY — plano de inferência local Android

## Decisão desta etapa

A PODOLSKY deve responder localmente no Android, sem servidor remoto, chave API ou serviço pago. A pesquisa web e as integrações externas permanecem capacidades opcionais, separadas do motor local.

## Runtime candidato

Avaliar `llama_flutter_android` (MIT, Android, llama.cpp, GGUF, geração em streaming e modelo ChatML). A documentação consultada indica Flutter 3.24+, Dart 3.3+, Android API 26+ e NDK r27+. O workflow Android atual já instala NDK r27, mas a compatibilidade real ainda precisa de compilação e teste num dispositivo.

Referência: https://pub.dev/packages/llama_flutter_android

## Modelo inicial

Usar Qwen2.5-0.5B-Instruct em GGUF. Começar com `Q4_K_M` para equilibrar qualidade e tamanho (aprox. 491 MB na distribuição oficial Qwen GGUF). Não incluir o modelo dentro do APK: armazená-lo na área privada da aplicação e permitir instalação explícita pelo utilizador.

Referência: https://huggingface.co/Qwen/Qwen2.5-0.5B-Instruct-GGUF

## Restrições de memória e dados

- O telefone tem 4 GB de RAM total; isso não significa 4 GB disponíveis para a aplicação.
- O ficheiro do modelo ocupa cerca de 491 MB, mas a inferência também precisa de memória para o runtime, contexto e cache KV.
- Começar com contexto curto (por exemplo, 1024 tokens), poucos threads e geração limitada; medir consumo e velocidade no telefone antes de aumentar.
- Não prometer velocidade nem estabilidade até testar no dispositivo real.
- O primeiro download do modelo exige Internet e consome aproximadamente o tamanho do ficheiro; depois de instalado, a inferência local não consome dados móveis.
- Não iniciar download automaticamente. Mostrar tamanho, origem, espaço necessário e pedir confirmação.
- Implementar download retomável, verificação SHA-256 e limpeza segura de ficheiros parciais antes de apresentar o modelo como instalado.

## Encaminhamento de pedidos

1. Perguntas comuns: motor local.
2. Pesquisa atual solicitada ou necessária: pesquisa web separada, apenas com a consulta atual; sem enviar histórico privado.
3. Sem Internet: continuar a responder localmente e explicar que dados atuais não podem ser confirmados.
4. OSINT técnico: manter os módulos públicos/locais existentes; reverse image remoto fica indisponível enquanto não houver fornecedor configurado e consentimento explícito.
5. Não manter fallback silencioso para servidor remoto nem inserir credenciais partilhadas na APK.

## Fora do âmbito autorizado

- Nenhum alojamento ou publicação de backend.
- Nenhum serviço pago, ativação de faturação, conta de fornecedor ou chave de serviço.
- Nenhuma compilação Release nesta etapa.
- Nenhum download automático de aproximadamente 491 MB.

## Critérios de aceitação antes da Release

- O APK abre mesmo sem modelo instalado.
- Existe controlo visível para instalar/remover o modelo e estado real de download.
- Download retoma após interrupção e valida SHA-256.
- O modelo carrega e responde sem Internet depois de instalado.
- A pesquisa web só é chamada quando necessária e nunca bloqueia o chat offline.
- Testar memória, aquecimento, latência, cancelamento e libertação do runtime no Android real.
- Validar ZIP extraído, checksum, assinatura e instalação do APK final.
