# Manifestos de pacote de lutador

Um JSON por lutador, com o mesmo `character_id` do `.tres` em
`data/characters/`. Ideia do Super Bash Folds (pacotes validados com
licença por asset), aprovada em 2026-12-19.

## Formato

```json
{
  "character_id": "balanced",
  "display_name": "Equilibrado",
  "package_version": 1,
  "usage_sources": ["res://scenes/player.tscn"],
  "notes": "Observações do pacote.",
  "assets": [
    {
      "path": "res://sprites/balanced/",
      "kind": "sprite_frames",
      "provenance": "Arte própria do autor, feita em ...",
      "license": "propria",
      "temporary_reference": false,
      "shared_ok": false,
      "notes": ""
    }
  ]
}
```

- `path`: arquivo ou pasta (pasta termina com `/` e cobre tudo abaixo).
- `provenance`: de onde o asset veio. Nunca inventar: se não souber,
  escreva que a origem não está registrada.
- `license`: licença real (`propria`, `MIT`, `CC BY 4.0` etc.) ou
  `desconhecida`. Licença desconhecida bloqueia publicação/venda.
- `temporary_reference`: `true` para sprite/arte de referência que
  precisa ser substituído antes de publicar ou vender.
- `shared_ok`: `true` só quando compartilhar o asset com outro lutador
  é intencional (ex.: efeito comum). Sprite do personagem
  compartilhado sem isso gera aviso.
- `usage_sources`: cenas de onde o validador lê os assets de mídia
  realmente usados (`ext_resource` de imagem/áudio/fonte). Asset usado
  e não declarado é erro.

## Como adicionar um lutador novo

1. Crie o `CharacterData` em `data/characters/<id>.tres`.
2. Copie um manifesto existente para `manifests/<id>.json` e ajuste
   `character_id`, `display_name`, `usage_sources` e os assets.
3. Declare cada asset com proveniência e licença reais; arte de
   referência entra como `temporary_reference: true` e
   `license: "desconhecida"` até ser substituída.
4. Rode o validador e corrija erros antes de considerar o pacote pronto:

```text
godot --headless --path . --script res://tools/validate_fighters.gd
godot --headless --path . --script res://tools/validate_fighters.gd -- --strict-publication
```

Saída: `0` sem erros (avisos permitidos), `1` com erros e, no modo
`--strict-publication`, `2` se houver bloqueio de publicação/venda.
