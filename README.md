# PODOLSKY

Assistente Android híbrido: experiência local para tarefas básicas e pesquisa na Internet para informação atualizada.

## Direção do projeto

- Flutter + Dart para a aplicação Android.
- Interface minimalista com ondas flutuantes animadas no centro.
- Estados visuais distintos: inativo, a ouvir, a pensar e a responder.
- Poucos controlos: voz, texto e definições.
- Pesquisa Web apenas quando necessária; não enviar conversas completas nem dados pessoais por omissão.
- Modelo local opcional, descarregado apenas após ação explícita do utilizador.
- Compilação Android Release através do GitHub Actions.

## Estado

Este é o início limpo do projeto. A primeira etapa prepara a aplicação e o pipeline de compilação. Voz real, pesquisa Web integrada, modelo local e ações Android serão implementados e testados em etapas separadas.

## Compilar localmente

Depois de gerar a estrutura Android com Flutter:

```bash
flutter pub get
flutter build apk --release
```

O APK de release fica em `build/app/outputs/flutter-apk/`.
