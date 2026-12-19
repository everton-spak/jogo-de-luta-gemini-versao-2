# Assets e licenca

Os sprites de referencia presentes neste repositorio servem apenas para
estudo e prototipacao local. Eles nao devem ser usados numa versao
comercial ou distribuida do jogo sem os direitos correspondentes.

Antes de publicar ou vender o jogo:

1. Substituir sprites, sons e fontes de terceiros por arte propria ou
   licenciada para uso comercial.
2. Registrar a origem e a licenca de cada asset mantido.
3. Remover do pacote final qualquer asset de referencia nao licenciado.

Esta pendencia nao e resolvida por codigo: ela exige arte nova ou licenca.

## Validador de pacote

Desde 2026-12-19 (ideia do Super Bash Folds), cada lutador declara os
assets que usa em `data/characters/manifests/<id>.json`, com
proveniencia e licenca por asset. Rode:

```text
godot --headless --path . --script res://tools/validate_fighters.gd
godot --headless --path . --script res://tools/validate_fighters.gd -- --strict-publication
```

No estado atual o validador passa sem erros, aponta 269 sprites
compartilhados entre Equilibrado e Zoner (mesmo sprite, Zoner tingido
de verde) e bloqueia publicacao/venda dos dois enquanto os sprites de
referencia tiverem licenca desconhecida. Formato do manifesto e como
adicionar lutador novo: `data/characters/manifests/README.md`.
