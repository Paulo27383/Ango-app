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


## Estado de implementação (16-12-2026)
A primeira camada executável está na app Flutter:
- `lib/core/osint/osint_query_planner.dart` prepara pesquisas públicas para nomes de utilizador, domínios e descrições visuais.
- `lib/core/osint/osint_investigation_service.dart` executa as pesquisas sequencialmente através do serviço Web e devolve as fontes à conversa.
- Formatos reconhecidos: `OSINT utilizador: nome`, `OSINT domínio: exemplo.ao`, `OSINT imagem: descrição`.
- A app já permite seleccionar uma fotografia da galeria e ler localmente campos EXIF JPEG comuns (fabricante, modelo, datas, orientação e GPS quando disponíveis), sem enviar o ficheiro para a Internet. O relatório alerta quando apresenta coordenadas GPS.
- A pesquisa por descrição continua a não ser pesquisa reversa de imagem. Comparação visual, pesquisa de cópias por fornecedor autorizado e conectores sociais oficiais ainda não estão implementados.
