# PODOLSKY AI — estado de implementação

Branch de trabalho: `feature/local-model-engine`
Pull request: #1 (rascunho; ainda não integrado em `main`).

## Implementado na branch
- Interface Flutter Android com uma única conversa, tema escuro e identidade visual animada. As novas capacidades são chamadas na mesma conversa.
- Cliente de conversa Cloudflare Workers AI com autenticação Bearer guardada em armazenamento seguro do Android. O cliente não contém o segredo no código.
- Pesquisa Web pública via DuckDuckGo, com resultados e URLs de origem apresentados na conversa. O serviço limita a transferência e interrompe-a se a ligação cair.
- Consultas OSINT técnicas públicas para DNS (A, AAAA, CNAME, MX, NS, TXT, CAA), leitura SPF/DMARC, RDAP de domínios/IPs, histórico público de certificados via crt.sh e prefixo/ASN via RIPEstat. IPs privados e reservados são rejeitados; os dados não identificam a localização física de uma pessoa.
- Pesquisa pública de nomes de utilizador indexados em Facebook, Instagram, TikTok, X/Twitter, LinkedIn, YouTube e Reddit através de DuckDuckGo. Não inicia sessão, não acede a perfis privados e não presume que resultados com o mesmo nome pertençam à mesma pessoa.
- Análise visual de fotografias com seleção da galeria na própria conversa, consentimento explícito antes do envio e limite de 3,8 MB.
- Antes do envio para a nuvem, a imagem é descodificada, orientada, redimensionada quando necessário e re-encodificada em JPEG. Os metadados EXIF/GPS/IPTC/XMP do original não são incluídos na cópia enviada.
- Extração local de metadados EXIF: os campos encontrados são apresentados na conversa e não são enviados ao Worker.
- Pesquisa textual opcional de pistas públicas após análise visual: só é acionada quando o pedido solicita aparições/publicações online; envia ao DuckDuckGo uma descrição curta (até 240 caracteres), nunca a fotografia. Os links encontrados são anexados à resposta. Não é pesquisa reversa nem confirmação de cópias exatas.
- Endpoint Worker `/v1/vision/analyze` preparado para Workers AI Gemma 4 Vision, com autenticação, validação de tipo/tamanho e sem fallback pago.
- Testes automatizados Flutter e Worker adicionados aos workflows de validação.

## Verificações concluídas
- Flutter validation: sucesso — [GitHub Actions run 49925780359](https://github.com/Paulo27383/Ango-app/actions/runs/49925780359).
- Worker tests: sucesso — [GitHub Actions run 49925737115](https://github.com/Paulo27383/Ango-app/actions/runs/49925737115).
- Estes resultados confirmam análise/testes automatizados na branch. Não confirmam uma inferência real no Worker publicado nem o funcionamento num telefone físico.

## Limitações e trabalho pendente
- A pesquisa reversa de imagens (descobrir páginas públicas que contenham a mesma imagem ou variantes) ainda não está implementada. A descrição visual da Gemma não equivale a pesquisa reversa.
- Pesquisa pública de conteúdo em Facebook, Instagram, TikTok, X, LinkedIn, YouTube e Reddit ainda não tem integrações específicas verificadas. Não se contornam contas privadas, autenticação ou restrições das plataformas.
- Foi investigada a opção Google Cloud Vision Web Detection: oferece 1.000 unidades Web Detection gratuitas por mês, mas a utilização requer configuração de Google Cloud e pode implicar faturação após o limite. Não foi integrada porque não corresponde a uma promessa de serviço ilimitado e sem custos.
- O endpoint de visão está apenas na branch; ainda não foi implantado nem testado com inferência real. O segredo de runtime `PODOLSKY_API_TOKEN` no Worker ainda precisa de confirmação de configuração.
- O Worker atual em produção não deve ser considerado atualizado com a rota de visão até existir implantação confirmada.
- A autenticação e autorização do criador/admin no servidor ainda não estão implementadas. Um token partilhado de API não prova a identidade do criador.
- A inferência é exclusivamente Cloudflare Workers AI. Não existe modelo local, instalador, botão de instalação nem fallback local ou pago.
- O PR #1 está em rascunho e apresenta conflito com a branch base. Não fazer merge automático nem forçado; primeiro reconciliar o conflito e rever todos os ficheiros incluídos.
- A quota gratuita do Workers AI é limitada e pode esgotar-se. A aplicação deve continuar a informar falhas de quota e não recorrer a serviços pagos.

## Regras de privacidade e Release
- Não enviar uma fotografia sem consentimento explícito; informar que o envio consome dados móveis/Wi-Fi.
- A extração EXIF permanece local. Só a versão re-encodificada sem metadados é enviada para análise visual.
- Nunca pedir, registar ou incluir tokens, passwords ou segredos no repositório ou APK.
- Não alegar que uma capacidade está ativa sem a respetiva integração e verificação real.
- Não gerar APK Release nem implantar o Worker até resolver o conflito do PR, concluir as verificações, rever a interface e obter aprovação explícita do utilizador.


## Continuidade de contexto — etapa inicial

- O histórico local continua a ser a fonte integral da conversa e permanece no dispositivo.
- O pedido ao cérebro na nuvem passa a incluir até 10 mensagens anteriores, com até 1.000 caracteres por mensagem, em vez de 6 mensagens limitadas a 350 caracteres.
- A instrução de sistema pede continuidade do objetivo em curso e respeito por decisões já tomadas.
- Isto melhora o contexto imediato, mas ainda não constitui memória persistente na nuvem nem memória de projetos. Essa etapa depende de autenticação de proprietário/conta validada no servidor e de armazenamento persistente provisionado; não se deve expor memória partilhada apenas com um identificador enviado pelo cliente.
