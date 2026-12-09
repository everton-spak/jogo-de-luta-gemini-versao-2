# Jogo de Luta — versão 2

Jogo de luta 2D em **Godot 4.6 / GDScript**, com arquitetura modular baseada
em componentes e uma **FSM Dimensional** para os lutadores.

> Nota: o `project.godot` está marcado como 4.7, mas o projeto é aberto e
> testado na Godot 4.6. Evite converter o projeto sem revisar as mudanças.

## Estado atual

- 118 scripts GDScript fora de `addons/`, cerca de 9 mil linhas.
- Cena de luta com Player1, Opponent, câmera de luta, MatchManager e HUD.
- Mapa global da FSM com 64 estados por lutador.
- Testado em Godot 4.6 headless por 600 frames, sem erro de script.
- Testes de regressão da Fase B passando: 18 checagens, 0 falhas.
- Fase C concluída: nomes corrigidos (DimensionalFSM, Movement, ThrowHurtBox,
  ProximityBox) e pastas sem espaços.
- Fase D concluída: dados dos 34 golpes em `data/moves/*.tres` (classe
  `MoveData`); balancear é editar o `.tres` do golpe, sem tocar em código.
- Teste da Fase D passando: 5 checagens, 0 falhas.

## Arquitetura

```text
Fighter (CharacterBody2D)
|-- Component
|   |-- InputComponent / InputBufferComponent
|   |   |-- InputHistory / Directional / Motion / Charge / Simultaneous
|   |   `-- MoveList: Shoryuken, Hadouken, Joudan, Tatsumaki,
|   |       Dodge, MeterCharge, Normal, Dash, Jump, Crouch
|   |-- AttackComponent        (startup -> active -> recovery)
|   |-- CancelComponent        (legalidade dos cancelamentos)
|   |-- PostureComponent
|   |-- ProjectileSpawnerComponent
|   |-- Hitbox / Hurtbox / ThrowHurtbox / ProximityBox
|   |-- Health / Hitstop / ScalingCombo / Stun / GuardMeter / WallSplat
|   `-- StateMachine (FSM Dimensional)
|       |-- MovementStateMachine (stand / crouch / air)
|       |-- AttackStateMachine   (stand / crouch / air, light / heavy)
|       |-- HurtFSM              (block, dizzy, guard broken, throw tech...)
|       `-- KnockdownFSM         (knockdown, grounded, wakeup)
|-- MatchManager (rounds, timer, banners, modo treino)
|-- FightCamera2D
`-- FightHUD
```

Cada estado tem dimensões de **postura** (`stance_dim`), **força**
(`strength_dim`) e **tier de cancelamento** (`cancel_tier_dim`). O input gera
uma query, a FSM resolve o estado folha e o `CancelComponent` decide se a
transição é permitida.

## Sistemas

- Ataques stand/crouch/air leves e pesados.
- Especiais: hadouken, tatsumaki, shoryuken, joudan e divekick.
- Cancelamentos por tier, janela de fase, gatling, self-cancel e hit confirm.
- Input com histórico, motions, charge e prioridade explícita
  (shoryuken antes de hadouken).
- Bloqueio, knockdown, wakeup, throw tech, dizzy, guard broken e wall splat.
- Hitstop, scaling de combo, stun, guard meter e medidor de especial.
- Modo treino com F1 e reinício com R.

## Como rodar

1. Abra o projeto na Godot 4.6 importando o `project.godot`.
2. Rode a cena principal com F5.

## Testes

```text
godot --headless --path . --script res://tests/test_fase_b.gd
godot --headless --path . --script res://tests/test_fase_d.gd
```

Saída esperada: `TESTE FASE B OK` (18 checagens, 0 falhas) e
`TESTE FASE D OK` (5 checagens, 0 falhas). Detalhes em
[`tests/README.md`](tests/README.md).

## Plano de desenvolvimento

O plano a partir desta versão está em
[`docs/plano-a-partir-da-versao-2.md`](docs/plano-a-partir-da-versao-2.md):
congelar e medir a base, testes de regressão, limpeza sem mudar gameplay,
dados de golpe centralizados em Resources, completar throw/guard/stun/IA/
treino, conteúdo e menus, e online apenas no fim, se for objetivo.

## Pendências conhecidas

- Sprites de referência não devem ir para uma versão comercial; trocar por
  arte própria ou licenciada antes de publicar. Ver
  [`docs/assets-e-licenca.md`](docs/assets-e-licenca.md).
- A física/colisão da Godot no núcleo dificulta replay e rollback online;
  tratar apenas se online virar objetivo.
- Ao fechar, a Godot avisa "resources still in use at exit" (scripts com
  referências tipadas cíclicas entre classes). Confirmado na cena principal;
  é só aviso de saída, sem efeito no gameplay. Remover as anotações de tipo
  reduziria o aviso, mas perderia segurança de tipos — não vale a troca.
