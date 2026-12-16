# PODOLSKY INTEL — OSINT integrado

## Objetivo
Adicionar capacidades de investigação de fontes abertas diretamente na conversa da PODOLSKY AI. A pessoa envia uma imagem, URL, domínio, nome de utilizador ou conjunto de referências e a assistente coordena ferramentas permitidas, devolvendo resultados com fontes, datas, limitações e nível de confiança.

## Fluxo principal
1. A conversa deteta se o pedido é análise de imagem, pesquisa de fonte pública, domínio/IP, ou cruzamento de referências.
2. Solicita apenas os dados necessários e verifica se o pedido é legítimo.
3. Consulta fontes públicas, APIs oficiais ou serviços com autorização.
4. Normaliza os resultados e regista a origem e data de recolha.
5. Compara evidências sem assumir que duas contas pertencem à mesma pessoa só por semelhança.
6. Produz um relatório legível na conversa, distinguindo factos, hipóteses e lacunas.

## Capacidades planeadas

### Imagens
- Extrair metadados disponíveis (EXIF) localmente, removendo ou ocultando coordenadas sensíveis por defeito.
- Preparar pesquisa reversa por fornecedores que permitam pesquisa de imagem e apresentar links de origem.
- Encontrar cópias e imagens visualmente semelhantes através de serviços autorizados.
- Analisar pistas de contexto visual (placas, monumentos, paisagem) sem afirmar localização exata sem evidência.
- Não identificar pessoas por reconhecimento facial nem localizar residência ou rotina de pessoa privada.

### Redes sociais
- Facebook, Instagram, TikTok, X, LinkedIn, YouTube e Reddit.
- Usar APIs oficiais, páginas publicamente acessíveis e métodos permitidos pelos termos de cada plataforma.
- Pesquisar páginas, publicações, canais e nomes de utilizador públicos quando acessíveis.
- Comparar identificadores e referências públicas, mas nunca declarar identidade comum sem evidência independente forte.
- Não contornar login, perfis privados, rate limits, CAPTCHA, bloqueios técnicos ou controlos de acesso.

### Infraestrutura e presença digital
- Domínios: DNS, RDAP/WHOIS quando disponível, certificados públicos, subdomínios apenas em fontes passivas autorizadas.
- IP: ASN, prefixo, geolocalização aproximada e reputação através de fontes adequadas; nunca tratar geolocalização IP como endereço físico.
- Email/domínio: verificações de configuração e exposição através de fontes autorizadas; não enumerar contas privadas nem testar credenciais.
- Documentos: metadados, autor declarado, software e datas, com aviso de que metadados podem ser alterados.

## Cruzamento de dados
Cada achado deve ser guardado como uma observação com:
- tipo de entidade (URL, domínio, conta pública, publicação, imagem, IP, organização);
- valor observado;
- plataforma/fonte;
- URL de origem;
- data de publicação se conhecida;
- data/hora de recolha;
- método e limitações;
- confiança e justificação.

Ligações entre achados são hipóteses até existir evidência corroborante. Utilizadores homónimos, nomes reutilizados, fotos copiadas e contas de paródia devem ser tratados como potenciais falsos positivos.

## Relatório
- Resumo executivo.
- Pergunta investigada e âmbito.
- Achados com links e datas.
- Matriz de evidências e confiança.
- Contradições e dados em falta.
- Limitações de cobertura.
- Recomendações para validação manual.

## Privacidade e segurança
- Foco em organizações, ativos próprios, conteúdo público e investigações com autorização.
- Não construir perfis invasivos de pessoas privadas.
- Não descobrir moradas, localização em tempo real, rotinas, contactos privados ou identidade de pessoas anónimas.
- Não usar reconhecimento facial para identificar desconhecidos.
- Não contornar controlos de acesso nem recolher dados de contas privadas.
- Minimizar retenção; permitir eliminar resultados e imagens enviados.
- Não usar material recolhido para treino sem consentimento, direitos e revisão próprios.

## Estado real
Este documento define a arquitetura e os limites. Ainda não existem conectores OSINT implementados, serviço de pesquisa reversa configurado, análise de imagem no backend ou cruzamento automático em produção. Cada integração deverá ser implementada e testada individualmente.


## Estado real da implementação (16-12-2026)
A implementação disponível na branch `feature/podolsky-own-model-foundation` inclui:
- Planeamento e pesquisa Web pública para nomes de utilizador, domínios, IPs e descrições visuais.
- Para nomes de utilizador, quatro grupos de pesquisa indexada que cobrem Facebook/Instagram, TikTok/X, LinkedIn/YouTube e Reddit.
- A pesquisa de nomes de utilizador valida o formato e apresenta explicitamente que uma correspondência não prova identidade.
- Para IPs e domínios, consultas técnicas públicas RDAP; para domínios também DNS e certificados públicos.
- Selecção de fotografia na galeria Android e leitura local de metadados EXIF JPEG comuns (fabricante, modelo, software, datas, orientação e GPS quando presentes). A leitura EXIF não envia a imagem.
- Pesquisa reversa opcional via Google Cloud Vision Web Detection: após consentimento explícito em cada utilização, o cliente envia a imagem ao backend autenticado; o endpoint limita uploads a 8 MB, valida MIME/assinatura e devolve correspondências exactas/parciais, imagens semelhantes e páginas públicas. O backend não guarda o ficheiro em armazenamento persistente, embora o processamento multipart possa usar buffer temporário.
- Testes automatizados para validação de utilizadores, IPs/domínios, leitura EXIF, assinatura/tamanho/MIME de imagens e validação de tokens Bearer.

Ainda não está implementado:
- APIs oficiais autenticadas para redes sociais.
- Integração do livro de evidências estruturado na interface/relatório OSINT e persistência de matriz de evidências; existe agora uma base testada para agrupar uma alegação de cada vez e assinalar contradições.
- Extração EXIF completa para HEIC/HEIF, PNG ou outros formatos.
- Backend de IA remoto publicado e disponível em produção.

Os resultados actuais dependem da indexação do motor de pesquisa, podem estar incompletos ou desactualizados e não permitem concluir que contas com o mesmo nome pertencem à mesma pessoa.


## Pesquisa reversa de imagem — configuração pendente
O código cliente e o endpoint autenticado estão implementados e a validação básica do upload/token tem testes automatizados. A integração só funcionará depois de activar a Cloud Vision API, configurar facturação e instalar a chave de conta de serviço no servidor. Os testes ainda não simulam toda a rota HTTP nem substituem uma verificação em ambiente publicado. A chave nunca deve entrar no APK nem no Git. A app pede autorização antes de cada envio. O serviço externo recebe a imagem; a PODOLSKY não a grava em armazenamento persistente. A pesquisa devolve pistas e URLs, não identificação facial nem prova de identidade. O servidor actual ainda usa autenticação partilhada de teste; não publicar a app com esse token embutido.


## Livro de evidências estruturado (fundação)
O módulo `lib/core/osint/osint_evidence_ledger.dart` introduz registos com identificador, chave de alegação, descrição, URL HTTP(S), data de recolha, data observada opcional, polaridade e limitação explícita. A avaliação distingue fonte única, presença em vários hosts e fontes contraditórias. Vários hosts não são tratados como prova de independência, exactidão ou identidade. Alegações diferentes não podem ser misturadas na mesma avaliação. Esta fundação ainda não é uma matriz automática ligada a todos os conectores OSINT.

## Privacidade da pesquisa Web
A síntese dos resultados Web envia ao motor remoto apenas o texto da pesquisa e os resultados recolhidos; o histórico anterior da conversa não é anexado a esse pedido de síntese. Perguntas normais ao motor remoto continuam a poder usar o contexto recente da conversa para manter continuidade.
