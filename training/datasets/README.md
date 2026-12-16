# Dados de aprendizagem PODOLSKY

Esta pasta não contém um corpus de treino pronto. Não preencher automaticamente com conversas do utilizador nem recolher dados de terceiros.

## O que pode entrar

- Texto criado pelo próprio projeto/equipa.
- Conteúdo com licença explícita compatível com treino de modelos.
- Exemplos cedidos voluntariamente pelo autor, com consentimento específico e revogável.
- Dados sintéticos escritos e revistos pela equipa, identificados como sintéticos.

Para cada linha JSONL, registar idioma, origem, licença/base de utilização, estado de revisão e consentimento. O consentimento para usar a aplicação não equivale a consentimento para treinar o modelo.

## O que não pode entrar

- Passwords, tokens, chaves API, documentos de identidade ou dados financeiros.
- Conversas privadas de outras pessoas, mensagens extraídas de contas ou perfis privados.
- Dados pessoais sensíveis ou informação usada para localizar, perseguir ou expor alguém.
- Conteúdo copiado da Web sem verificar licença e direitos de utilização.
- Exemplos que ainda estejam pendentes de revisão.

## Processo

1. Guardar a origem e a licença de cada fonte.
2. Remover segredos e dados pessoais desnecessários.
3. Verificar direitos de utilização e consentimento explícito.
4. Rever factualidade, português, segurança e qualidade.
5. Marcar como `approved` só depois da revisão humana.
6. Guardar o dataset fora do Git, com acesso restrito e hash para rastreabilidade.
7. Manter um conjunto de avaliação separado do treino para medir regressões.
