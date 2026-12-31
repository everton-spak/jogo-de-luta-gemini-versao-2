# Fase B — testes de regressão da versão 2

Testes headless para `everton-spak/jogo-de-luta-gemini-versao-2`, criados a
partir do plano em `plano-a-partir-da-versao-2.md`.

## Como usar

1. Copie a pasta `tests/` para a raiz do projeto da versão 2.
2. Rode com a Godot 4.6:

```text
godot --headless --path . --script res://tests/test_fase_b.gd
```

Saída esperada: `TESTE FASE B OK`, com 18 checagens e 0 falhas.
Se algo quebrar, o teste lista as falhas e sai com código 1.

## O que é testado

- A cena `scenes/cenario.tscn` carrega, com Player1, Opponent e MatchManager.
- A FSM do Player1 liga e monta o mapa global de estados (64 estados).
- Roteamento dimensional por postura:
  - hadouken agachado -> `CrouchHadoukenLight`
  - hadouken em pé -> `StandHadoukenLight`
  - hadouken aéreo pesado -> `AirHadoukenHeavy`
  - shoryuken -> `ShoryukenLight`
- Prioridade de input: a sequência F, D, DF + soco leve gera query de
  shoryuken, não de hadouken.
- Cancelamento: normal -> special permitido; special -> normal barrado.

## Resultado registrado

Em 8 de dezembro de 2026, rodando numa cópia da versão 2 com Godot 4.6
headless: **18 checagens, 0 falhas, TESTE FASE B OK**. Restaram apenas os
avisos já conhecidos de recursos ainda em uso ao fechar.

## Hot-reload de move data

`test_hot_reload.gd` (7 checagens): no modo treino, editar e salvar um
`.tres` em `data/moves/` reaplica os números nos estados dos dois
lutadores sem reiniciar a cena (polling de hash a cada 0,5 s no
MatchManager). Rode com
`godot --headless --path . --script res://tests/test_hot_reload.gd`.

## Gravacao do dummy

`test_dummy_record.gd` (8 checagens): no treino, F5 grava inputs
controlando o oponente (Player1 fica parado) e F6 reproduz a sequencia
em loop via override, pra treinar defesa/punicao. Rode com
`godot --headless --path . --script res://tests/test_dummy_record.gd`.

## Fase F (blueprint FightingChampion)

`test_fase_f.gd` (31 checagens): CharacterData em `data/characters/`
(mistura Zoner/Grappler/Rushdown soma 1.0, triangulo de vantagem no dano,
espelho = 1.0), segundo personagem Zoner de charge (Tras->Frente+soco =
blast, Baixo->Cima+chute = flash, counter-hit x1,5; HK+HP continua charge
de medidor), selecao de personagem ao abrir (A/D escolhe, Enter luta,
F8 reabre; F1 treino direto da selecao) e dificuldade da IA em niveis
(F7 alterna Facil/Normal/Dificil; Normal = numeros anteriores). Rode com
`godot --headless --path . --script res://tests/test_fase_f.gd`.

## Wall cling/jump e air dash (blueprint Fase F, item 3)

`test_wall_airdash.gd` (18 checagens): LP+LK no ar = air dash (uma vez
por pulo, reseta ao pousar; LP+LK no chao continua dash), segurar em
direcao a parede no ar = wall cling breve deslizando, Cima+longe da
parede = wall jump pra fora do canto. Vale pros dois personagens. Rode
com `godot --headless --path . --script res://tests/test_wall_airdash.gd`.

## Combo Trials no treino

`test_combo_trials.gd` (19 checagens): no treino, F9 liga/desliga os
Combo Trials guiados e F10 pula pro proximo. Sequencias por personagem
em `data/trials/*.tres` (3 do Equilibrado, 3 do Zoner), exibidas como
checklist no HUD; cada golpe que conecta (hit-confirm via signal
`hit_confirmed` do CancelComponent, incluindo projétil) marca o passo,
golpe errado, dummy caindo ou timeout entre passos reinicia a tentativa
e as posicoes, e completar avanca pro proximo trial com banner. Rode com
`godot --headless --path . --script res://tests/test_combo_trials.gd`.

## Frame meter + frame data no treino

`test_frame_data.gd` (42 checagens): no treino, F11 liga/desliga o frame
meter e o painel de frame data do golpe atual do P1 (ideia do SF3comp).
Startup/active/recovery reais vem do `.tres` do golpe (etapa 2 do
determinismo), com a variante close/far resolvida e o spawn do
projetil quando houver. A vantagem on hit/on block e medida na pratica
(frame em que o defensor volta a agir menos frame em que o atacante
volta a agir; blockstun usa o mesmo valor do hitstun neste jogo), com
calculo teorico imediato pelo total do `.tres`. Knockdown/juggle nao
gera vantagem simples. Rode com
`godot --headless --path . --script res://tests/test_frame_data.gd`.

`test_frame_data_real.gd` (21 checagens): etapa 2 do determinismo —
todo golpe folha com active+recovery > 0 e total medido da animacao
quando ela era o relogio (excecoes: `.tres` de FSM pai zerados;
shoryuken/flash com total nominal e fim pela fisica; joudan com
relogio sem o freeze de viagem), golpe encerrando pela contagem mesmo
com sprite pausado/forcado, carga congelando a contagem sem mudar o
timing pos-release, projetil nascendo no `spawn_tick`, variante
close/far com duracoes proprias e o tick extra do relogio no fim do
hitstop (sprite avancava com a FSM congelada). Rode com
`godot --headless --path . --script res://tests/test_frame_data_real.gd`.

## Harness de balanceamento IA x IA + fuzz

`test_balance_harness.gd` (32 checagens): relogio virtual
(`SimClock`, desligado = relogio real), seed fixa na IA, partida
CPU x CPU deterministica (mesma seed = mesmo vencedor, frames e HP
final), round-robin curto com relatorio de win rate, matriz completa
automatica (descoberta do roster, confrontos direcionados e
mirrors, sinalizacao fora da faixa 45-55%, determinismo por seed)
e fuzz curto sem violacoes. Rode com `--fixed-fps` pra simular rapido:
`godot --headless --fixed-fps 60 --path . --script res://tests/test_balance_harness.gd`.

A ferramenta em si fica em `tools/run_balance.gd`:
`--mode=sim --matches=4 --rounds=2 --level=2 --seed=12345` roda o
round-robin (balanced/zoner dos dois lados e mirrors) e imprime o
win rate; `--mode=matrix --matches=20 --rounds=2 --level=2
--seed=12345` descobre o roster em `data/characters/*.tres`, roda
todos contra todos dos dois lados incl. mirrors e imprime a
tabela-resumo sinalizando confrontos fora da faixa de equilibrio
de 45-55% (mirrors a parte); `--mode=fuzz --frames=36000
--seed=12345` injeta inputs
aleatorios nos dois lutadores checando invariantes a cada frame.

## Cancel por resultado (etapa 1)

`test_cancel_por_resultado.gd` (27 checagens): listas
whiff/block/hit/neutral do CancelComponent reproduzindo as regras
anteriores (tier, gatling, self-cancel, hit-confirm exigido ou nao,
limite de special-cancels), anti-loop de golpes ja usados na
sequencia fora do self-cancel permitido e reset ao voltar ao neutro.
Rode com
`godot --headless --path . --script res://tests/test_cancel_por_resultado.gd`.

## Snapshot e restauracao (determinismo etapa 3)

`test_snapshot.gd` (36 checagens): snapshot do estado completo da
luta (`components/game/StateSnapshot.gd`, Dictionary serializavel)
e restauracao repetida do mesmo snapshot. Prova central: partida
IA x IA seed 12345, snapshot no frame 300, continua ate 600; restaura
o frame 300 e re-simula com a IA viva (estado/RNG da IA restaurados,
nao inputs gravados) ate 600 com hash identico frame a frame, duas
vezes (a segunda de copia serializada via `var_to_bytes`), sem mutar
o snapshot. Cenarios forcados: snapshot durante a intro e durante o
revive do treino (sequencias do MatchManager como contadores, nao
corrotinas), golpe de projetil em recovery com projetil vivo que
acerta na continuacao, durante hitstop e durante pausa de carga com
o botao segurado. Rode com `--fixed-fps` pra simular rapido:
`godot --headless --fixed-fps 60 --path . --script res://tests/test_snapshot.gd`.

## Fisica fixa (determinismo etapa 4)

`test_fisica_fixa.gd` (22 checagens): fisica propria em ponto fixo
(`components/game/SimPhysics.gd`, 1px = 1024 subpixels) no lugar do
corpo/slide/areas da engine. Trava estatica de que o nucleo nao usa
corpo fisico, slide, area nem shape da engine; unidade do ponto fixo
(integracao impar espelhavel, resto acumulado exato em 60 ticks,
AABB encostada nao sobrepoe e com 1 subpixel sobrepoe, circulo-AABB
do projetil); cena (pouso no chao exato, parede, pushbox simetrico
sem deslocar o ponto medio, proximity entra/sai, hitbox encostada na
borda nao acerta e com 1px de overlap acerta) e a prova central:
partida mirror gravada pelos inputs re-simulada com inputs espelhados
e lados trocados com hash espelhado identico frame a frame (a
assimetria de ~0,5px da ordem de processamento da engine fechou).
A deteccao reproduz o atraso de 1 tick que ligar/desligar a shape
tinha na engine (estado das caixas capturado no inicio do tick),
entao o timing de hit nao andou. Rode com `--fixed-fps`:
`godot --headless --fixed-fps 60 --path . --script res://tests/test_fisica_fixa.gd`.

## Rollback online (determinismo etapa 5)

`test_rollback.gd` (28 checagens): rollback online 1v1
(`components/game/RollbackSession.gd` núcleo desacoplado do
transporte, `RollbackSnapshot.gd` snapshot rápido do anel,
`OnlineMatch.gd` UDP direto host/entrar por IP:porta). Provas:
passo manual da sessão == tick de física da engine (mesma
sequência de inputs em bitmask, hash idêntico frame a frame por
1.000 frames de luta, HP final igual); dois pares lógicos (duas
cenas/sessões) trocando pacotes de verdade com latência
artificial de 6–10 frames com jitter e input delay 2 — predição
errada corrigida por rollback (profundidade máxima dentro da
janela de 16) e hash confirmado idêntico dos dois lados em todos
os frames e igual à referência lockstep sem latência; custo
médio medido capture ~2,6–2,9 ms / restore ~2,2 ms / passo
~0,6 ms (o snapshot serializável da etapa 3 custava ~81/18 ms);
input delay respeitado; stall sem input remoto além da janela
para de avançar e retoma sem desync; desync injetado (hash
adulterado no pacote) detectado, reportado e com a sessão
travada; transporte real em loopback UDP 127.0.0.1 (handshake
host/guest, 420 frames confirmados com hash igual, desconexão
limpa via BYE). Loopback prova o transporte local; online entre
máquinas diferentes não é provado aqui (NAT/port forwarding e
jitter real ficam pra teste em duas máquinas). Rode com
`--fixed-fps`:
`godot --headless --fixed-fps 60 --path . --script res://tests/test_rollback.gd`.

## Prompts dinamicos por dispositivo

`test_prompts_dinamicos.gd` (29 checagens): prompts do P1 lendo o
binding real do rebinding F12 (`components/input/InputPrompts.gd`,
ideia do DARKLINGS). Remapear muda o prompt na linha do rodape, no
painel de comandos F2 e na linha de botoes dos Combo Trials; apertar
botao/eixo de controle troca o ultimo dispositivo e o rotulo, com
fallback prefixado pro binding real quando ele e do outro
dispositivo ("Teclado: Q" / "Controle: Botao X (2)"); eco de
teclado, soltar botao e eixo na zona morta nao trocam; acao sem
binding mostra "(sem tecla/botao)". Integracao: banner de selecao
mostra esquerda/direita remapeados (H/J do online fixos), redesenha
ao trocar de dispositivo, rodape/painel do HUD rotulam o controle e
navegar na selecao pelo botao ligado a esquerda/direita funciona.
Rode com
`godot --headless --path . --script res://tests/test_prompts_dinamicos.gd`.

## Prioridade de transicao declarada em dados

`test_prioridade_transicao.gd` (21 checagens): a ordem de avaliacao
dos moves e o desempate do roteador dimensional moram em
`data/priority/transition_priority.tres` (ideia do SunForce,
2026-12-22), reproduzindo a ordem efetiva anterior (ZonerFlashMove,
JumpMove, 623 antes de 236, compostos antes dos normais; 68 estados
na ordem anterior). O teste trava essa ordem, prova que reordenar a
entrada nao muda quem vence, que nome nao declarado cai pro fim sem
travar, e confere o validador `tools/validate_priority.gd`
(faltando/duplicado/desconhecido = erro; empate dimensional entre
irmaos = nota com o desempate declarado; projeto real sem erros,
16 moves e 68 estados). Rode com
`godot --headless --path . --script res://tests/test_prioridade_transicao.gd`.

## Caixas: correcao dos deslocamentos obvios

`test_caixas_deslocamento.gd` (32 checagens): trava offset/tamanho
das hitboxes corrigidas em 2026-12-22 (HP/LK/HK aereos sobem para o
membro, LK/HK agachados descem para o pe/perna, HP agachado e LP
aereo com caixa propria no lugar da generica do `MoveData`), a borda
de alcance preservada em todos e a sobreposicao dos chutes agachados
com a hurtbox de quem esta no chao. Os centros finais sao os da
auditoria de referencia menos o deslocamento de exibicao do sprite
por postura; com o deslocamento incluido, os chutes agachados
ficavam abaixo do chao e nao acertavam oponente no chao. Rode com
`godot --headless --path . --script res://tests/test_caixas_deslocamento.gd`.

## Caixas fase 2: normais em pe

`test_caixas_fase2.gd` (12 checagens): trava offset/tamanho perto e
longe dos normais em pe apos a fase 2 das caixas (2026-12-22) e as
bordas de alcance preservadas. Rode com
`godot --headless --path . --script res://tests/test_caixas_fase2.gd`.

## Caixas fase 3: alcance e janela ativa

`test_caixas_fase3.gd` (22 checagens): trava caixa da referencia dos
normais agachados/aereos, active publicado (x4 dos ticks da
referencia, o mais perto da faixa 45-55% entre minimo/x1/x2/x4
medidos) com total preservado, active perto/longe dos normais em pe
e divekick/throw intactos (fase 4). Rode com
`godot --headless --path . --script res://tests/test_caixas_fase3.gd`.

## Caixas fase 5: hurtbox por postura

`test_caixas_fase5.gd` (19 checagens): trava hurtbox em pe/agachada/
aerea da fase 5 (2026-12-22), largura em pe preservada (fase 4),
corpo/pushbox intacto, fundo no chao, sweep/LK agachado sobrepondo
hurtbox em pe e agachada, jump-in HP/LK aereo a +50px acertando
defensor em pe e nao agachado, e divekick/throw intactos. Rode com
`godot --headless --path . --script res://tests/test_caixas_fase5.gd`.

## Caixas Ryu: deslocamentos obvios

`test_caixas_ryu_deslocamento.gd` (58 checagens): trava os overrides
do Balanced com os deslocamentos obvios do SHINRYU 2.0 (2026-12-22) —
HP perto, LP/HP/LK aereos e LK/HK agachados com centro/altura do
sprite do Ryu e borda de alcance preservada, dano/frame
data/cancel/janela ativa identicos ao compartilhado, Zoner sem esses
overrides, sweep/LK agachado sobrepondo hurtbox em pe e agachada e
jump-ins coerentes. Sem pacote de alcance. Rode com
`godot --headless --path . --script res://tests/test_caixas_ryu_deslocamento.gd`.

## Caixas Ryu fase 2: normais em pe

`test_caixas_ryu_fase2.gd` (26 checagens apos a fase 3): trava os overrides do
Balanced dos normais em pe com centro Y/altura do SHINRYU 2.0 e
largura/borda de alcance preservadas (2026-12-23), dano/frame/
cancel/janela identicos ao compartilhado, Zoner sem esses overrides
e HK perto mantido sem inventar caixa (sem acao 245 no AIR). Rode com
`godot --headless --path . --script res://tests/test_caixas_ryu_fase2.gd`.

## Caixas Ryu fase 3: pacote de alcance

`test_caixas_ryu_fase3.gd` (89 checagens): trava os overrides do
Balanced com alcance do SHINRYU 2.0 e janela ativa perto dos ticks
da referencia (2026-12-23), total de cada golpe preservado,
dano/cancel identicos, Zoner sem esses overrides e bordas de
alcance perto/longe e simples. Rode com
`godot --headless --path . --script res://tests/test_caixas_ryu_fase3.gd`.

## Caixas Ryu fase 4: especiais

`test_caixas_ryu_fase4.gd` (92 checagens): trava os overrides de
especiais do Balanced (shoryuken, tatsumaki nas tres posturas,
joudan, divekick, throw) com caixa unica documentada, janela ativa,
total/dano/cancel preservados e Zoner intacto (2026-12-23). Rode com
`godot --headless --path . --script res://tests/test_caixas_ryu_fase4.gd`.

## Caixas Ryu fase 5: hurtbox por personagem

`test_caixas_ryu_fase5.gd` (16 checagens): trava a hurtbox por
personagem via CharacterData — Balanced com a do SHINRYU 2.0,
Zoner com a anterior, troca/restaura ao trocar de personagem,
corpo/pushbox intacto, sweep/LK agachado e jump-ins coerentes
(2026-12-23). Rode com
`godot --headless --path . --script res://tests/test_caixas_ryu_fase5.gd`.

## Alinhamento visual dos sprites

`test_alinhamento_visual.gd` (21 checagens): trava os offsets Y de
display por personagem/postura/animacao (CharacterData sprite_y_* +
sprite_anim_y_offsets, aplicados em AnimatedSprite2D.offset pelo
PostureComponent, divididos pela escala do sprite ao aplicar —
erro inicial aplicava o valor cru e o personagem flutuava no
idle; o teste trava o pe RENDERIZADO perto do chao), o corte do
fundo das hitboxes agachadas
compartilhadas em y=130 com topo/borda/dano/janela preservados, e
corpo/hurtbox/posicao base intactos (2026-12-23). Rode com
`godot --headless --path . --script res://tests/test_alinhamento_visual.gd`.

## Cobertura da hurtbox

`test_cobertura_hurtbox.gd` (28 checagens): trava a recentralizacao
aerea dos dois e os ajustes finos de agachado, fundo y=130 em
pe/agachado, sobra vazia <=15px em pe/agachado e topo aereo
<=25px no frame do meio, centro Y aereo perto do sprite,
corpo/pushbox e throw intactos, rasteiras e jump-ins coerentes
(2026-12-23). Rode com
`godot --headless --path . --script res://tests/test_cobertura_hurtbox.gd`.

## Barra S-Groove

`test_barra_s_groove.gd` (18 checagens): a barra de energia do HUD
estilo S-Groove (escolha do autor em 2026-12-23) tem 28 segmentos
que acendem um a um com o meter real — vazia, metade, quase cheia
com fronteira parcial proporcional, cheia/MAX destacado, gasto
apagando segmentos e P2 espelhado acendendo da direita. Rode com
`godot --headless --path . --script res://tests/test_barra_s_groove.gd`.

## Stance de combate declarada em dados

`test_stance_declarada.gd` (36 checagens): a dimensao de stance
(ideia do Black Trigram, aprovada em 2026-12-23) — Balanced/Zoner
com stance unica "base" e os 33 golpes folha no pool, validador
`tools/validate_stances.gd` sem erros no projeto e pegando erros
plantados (stance inicial inexistente, golpe fantasma, stance
vazia, golpe fora de qualquer pool, estado de troca inexistente),
lutador sintetico de duas stances com pools diferentes e golpe
universal, troca permitida em neutro e recusada em
ataque/hitstun/blockstun/K.O., golpe fora do pool recusado no gate
e em transicao direta sem gastar meter, hash mudando com a stance,
snapshot restaurando a stance exata com re-simulacao convergente,
reset de round voltando pra inicial e debug mostrando a stance.
Rode com
`godot --headless --fixed-fps 60 --path . --script res://tests/test_stance_declarada.gd`.

## Condicoes nomeadas com escopo

`test_condicoes_nomeadas.gd` (30 checagens): o registro de
condicoes nomeadas (ideia do Fray, aprovada em 2026-12-24) —
condicoes declaradas em dados no CharacterData (escopo global
`conditions`, sobrescrita local por stance em
`stance_condition_overrides` so com `override: true`, papel em
`condition_usage` separando pre-requisito de avanco), inversao
(`not`) e referencia explicita ao global, validador
`tools/validate_conditions.gd` sem erros no projeto e pegando
erros plantados (condicao desconhecida no uso/referencia,
duplicada no uso, fonte invalida, sombreamento nao declarado,
sobrescrita em stance/condicao inexistente), resolucao
global/local com lutador sintetico, carga direcional e pool
lidos pelo registro, pre-requisito verdadeiro sem virar avanco,
aterrissagem do FallState pelo avanco `no_chao` e snapshot com
re-simulacao convergente. Balanced/Zoner declaram o padrao sem
sobrescrita: comportamento identico.
Rode com
`godot --headless --fixed-fps 60 --path . --script res://tests/test_condicoes_nomeadas.gd`.

## Whiff-lag declarativo por golpe

`test_whiff_lag.gd` (24 checagens): o whiff-lag declarativo
(ideia do Rivals of Aether, aprovada em 2026-12-25) —
`whiff_recovery_multiplier` no .tres com padrao neutro 1.0
nos 64 golpes reais (nenhum com whiff-lag ativo), conta
round(recovery x mult) com .5 pra cima, sintetico 1.5
alongando so a recovery sem contato no corpo-a-corpo
(StandLightPunch far 31f -> 44f) e no projétil
(StandHadoukenLight 59f -> 67f), hit e block sem alongar,
contato real voltando a recovery efetiva pra normal,
validador `tools/validate_whiff_lag.gd` sem erros no
projeto e pegando mult fora da faixa 1.0..2.0, ausente e
sem recovery (aviso), painel F11 mostrando recovery no
whiff e multiplicador, e snapshot no meio da recovery
alongada restaurando golpe/whiff/recovery efetiva com
re-simulacao convergente. Rode com
`godot --headless --fixed-fps 60 --path . --script res://tests/test_whiff_lag.gd`.

## Orcamento de combo no defensor

`test_orcamento_combo.gd` (31 checagens): o orcamento
anti-reset na versao do autor, sem botao de burst (ideia do
Skullgirls 2nd Encore, aprovada em 2026-12-26) —
`combo_budget_cost` no .tres com padrao 0 nos 64 golpes
reais e fatores 1.0 nos personagens reais, sintetico
acumulando so em hit (block e whiff nao), hit que cruza o
teto rendendo normal e o seguinte (reset) com dano metade e
pushback x1.5, decaimento so apos os frames declarados
livre em neutro e retorno ao normal apos esvaziar, canto
transferindo o afastamento extra pro atacante recuar sem o
defensor atravessar a parede, projétil acumulando o custo,
validador `tools/validate_combo_budget.gd` sem erros no
projeto e pegando custo negativo/ausente, teto 0, fatores
fora da faixa e decaimento 0 (aviso), painel F11 mostrando
medidor/teto/custo/fatores, e snapshot restaurando
medidor/contador de neutro/recuo com re-simulacao
convergente. Rode com
`godot --headless --fixed-fps 60 --path . --script res://tests/test_orcamento_combo.gd`.

## Cooldown declarativo por golpe e grupo

`test_cooldown.gd` (37 checagens): o cooldown de skill do
Granblue Fantasy Versus: Rising (aprovado em 2026-12-27) —
`cooldown_frames`/`cooldown_group`/`cooldown_start` no .tres
com padrao neutro 0/grupo vazio/uso nos 64 golpes reais,
sintetico armando no uso e recusando no gate e em transicao
direta ate expirar, grupo compartilhando o bloqueio
(inclusive membro frames 0), contato armando em hit e block
e limpando sem cooldown no whiff, fim_projetil pendente
enquanto o projetil voa e armando quando ele some, recusa
sem gastar medidor nem carga direcional, reset de round
zerando, validador `tools/validate_cooldown.gd` sem erros no
projeto e pegando frames fora da faixa/ausente, gatilho e
grupo invalidos e avisos de fim_projetil sem projetil e
grupo de um membro, painel F11 mostrando
frames/grupo/gatilho/restante/pendente, e snapshot
restaurando timer/pendencia com re-simulacao convergente.
Rode com
`godot --headless --fixed-fps 60 --path . --script res://tests/test_cooldown.gd`.

## Status temporario declarativo empilhavel

`test_status_temporario.gd` (38 checagens): os ailments do
Persona 4 Arena Ultimax (aprovado em 2026-12-29) —
`status_id`/`status_duration_frames`/`status_clear_on_hit`
no .tres com padrao desligado nos 64 golpes reais e
regra/parametros no CharacterData (maximo 3 simultaneos,
refresh pela maior duracao, mais antigo sai), sintetico
aplicando so no contato limpo e no grab (block nao
aplica), afetado limpando clear_on_hit ao acertar limpo
(golpe bloqueado nao limpa), veneno tickando a cada 60f
sem matar (para em 1 HP), dreno transferindo medidor
pro oponente, trava multiplicando velocidade por 0.5,
condicoes `tem_*` lendo o status, expiracao por frames,
reset de round limpando, validador
`tools/validate_status.gd` sem erros no projeto e
pegando id desconhecido, duracao fora da faixa, clear
nao booleano, maximo simultaneo e parametros invalidos,
painel F11 mostrando status do golpe e ativos do
defensor, e snapshot restaurando lista/timers com
re-simulacao convergente. Rode com
`godot --headless --fixed-fps 60 --path . --script res://tests/test_status_temporario.gd`.

## Janela de armadura declarativa por golpe

`test_armadura.gd` (33 checagens): o Power Crush do
Tekken 8 (aprovado em 2026-12-30) —
`armor_start_frame`/`armor_end_frame`/`armor_max_hits`/
`armor_damage_multiplier`/`armor_vs`/
`armor_absorb_delay_frames` no .tres com padrao
desligado nos 64 golpes reais, sintetico absorvendo
mid/high no padrao high,mid tomando dano x0.5 sem
interromper o golpe, baixo e throw vencendo, block
sem consumir, fora da janela sem absorver, max_hits
esgotando, KO vencendo sem consumir, trade absorvendo
dos dois lados, projetil mid absorvido, atraso
congelando o relogio do golpe, reset de round
limpando, validador `tools/validate_armor.gd` sem
erros no projeto e pegando janela invertida, tipo
desconhecido/repetido e faixas invalidas, painel F11
mostrando a declaracao e os hits restantes do
defensor, e snapshot restaurando hits restantes com
re-simulacao convergente. Rode com
`godot --headless --fixed-fps 60 --path . --script res://tests/test_armadura.gd`.

## Grafo de cancels + testador de combos existentes

`test_grafo_combos.gd` (29 checagens): o grafo de cancels do
Framesmith adaptado (aprovado em 2026-12-31) —
`tools/combo_graph.gd` monta as rotas golpe -> golpe por
resultado (whiff/block/hit/neutral) a partir do CancelComponent,
dos golpes folha e dos `.tres` com overrides (344 rotas por
resultado e personagem, 198 executaveis por postura no hit),
marcando categoria da regra (tier/gatling/self), rotas mortas,
sem entrada por cancel e ciclos, com mapa deterministico em
`docs/grafo-de-cancels.md`/`.json`; `tools/run_combo_tester.gd`
executa as rotas executaveis na simulacao real e diagnostica
elo a elo (pegou, muito separado, perto demais, passou por
baixo no aereo, sem ativacao, defensor ja livre) em
`docs/testador-de-combos.md`. O teste trava grafo sintetico
conhecido, classificador de whiff sintetico
(separado/perto/por baixo), grafo real dos 2 personagens,
rota real de trial conectando como combo, LP longe whiff
muito separado, aereo alto nao pegando, block e determinismo
do diagnostico. Nao cria combo novo nem excecao de cancel.
Rode com
`godot --headless --fixed-fps 60 --path . --script res://tests/test_grafo_combos.gd`.
