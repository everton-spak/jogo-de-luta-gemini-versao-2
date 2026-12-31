# Jogo de Luta — versão 2

Jogo de luta 2D em **Godot 4.6 / GDScript**, com arquitetura modular baseada
em componentes e uma **FSM Dimensional** para os lutadores. Os números dos
golpes e personagens moram em arquivos de dados `.tres`: balancear e ligar
os mecanismos declarativos descritos abaixo é editar dado, sem tocar no
código da engine do jogo.

> Nota: o `project.godot` está marcado como 4.7, mas o projeto é aberto e
> testado na Godot 4.6. Evite converter o projeto sem revisar as mudanças.

## Como rodar

1. Abra o projeto na Godot 4.6 importando o `project.godot`.
2. Rode a cena principal com F5.
3. Na seleção, A/D escolhem o personagem e Enter luta. F8 volta para a
   seleção, F1 entra no treino e F12 remapeia os controles do P1.

## Estado resumido

- 2 lutadores jogáveis hoje: **Equilibrado** e **Zoner**. Os outros 4 do
  blueprint e a arte própria ainda faltam.
- FSM dimensional com 68 estados declarados por lutador, 64 arquivos
  `.tres` de golpes (golpes folha, variantes e overrides por personagem).
- Suíte de regressão: **1.349 checagens em 55 arquivos, 0 falhas**.
- Matriz de balanceamento IA×IA atual (seed 12345, Difícil, 20 partidas
  por confronto): Equilibrado **35,0%** sem mirrors (14–26), com assimetria
  de lado a observar no playtest. IA×IA é medição, não veredito humano; o
  balanceamento fica como está até o playtest ou nova decisão do autor.
- Online 1v1 com rollback provado em loopback e latência artificial;
  ainda não testado entre duas máquinas reais.
- Os sprites atuais são referência de desenvolvimento. O jogo **não está
  pronto para publicar ou vender** até a arte ser própria ou licenciada;
  ver [`docs/assets-e-licenca.md`](docs/assets-e-licenca.md).

## Lutadores

### Equilibrado (Balanced)

Lutador de motions, sem charge: 236 + soco (hadouken), 623 + soco
(shoryuken), 214 + chute (tatsumaki), joudan e divekick, além dos normais
em pé, agachado e no ar. Vida 1.000. Mistura de arquétipos
0,3 Zoner / 0,2 Grappler / 0,5 Rushdown. A CPU dele prefere lutar a 180px,
pressiona e pune bastante.

### Zoner

Lutador de charge: segurar trás → frente + soco solta o projétil (blast) e
segurar baixo → cima + chute é o anti-aéreo (flash). Não usa 236/623.
Vida 950 e counter-hit de 1,25×. Mistura 0,7 Zoner / 0,1 Grappler /
0,2 Rushdown; pelo triângulo de arquétipos, bate cerca de +5,95% no
Equilibrado (no mirror, o dano não muda). O blast leve tira 65 e não dá
chip no block; o pesado dá chip. A CPU dele prefere 560px e recua para
carregar.

Os dois têm dash, air dash (uma vez por pulo), wall cling/wall jump,
dodge, throw com tech, super throw, guard/stun com guard break e dizzy,
e golpes de carga segurando o botão (forte com 1,2s, super com 3s;
reapertar depois de soltar só reacende o brilho, sem mudar o golpe).

## Controles padrão do P1

| Ação | Tecla |
|---|---|
| Mover / agachar / pular | Setas |
| LP (soco leve) | A |
| HP (soco forte) | D |
| LK (chute leve) | S |
| HK (chute forte) | Z |
| Dash (no ar: air dash) | LP+LK |
| Throw / throw tech | LK+HP |
| Dodge | LP+HK |
| Carregar medidor | segurar HK+HP |

F12 na seleção remapeia direções e botões para outra tecla ou botão de
gamepad (conflito troca os bindings, R restaura o padrão) e salva em
`user://key_bindings.cfg`. As telas mostram o binding real do último
dispositivo usado (prompts dinâmicos), nunca uma tecla que não dispara a
ação.

## Sistemas explicados

### FSM dimensional e prioridade declarada

Cada estado do lutador tem dimensões de postura (em pé/agachado/ar),
força (leve/pesado) e tier de cancelamento. O input gera uma consulta, a
FSM resolve o estado folha e o `CancelComponent` decide se a transição é
permitida. Quem vence um empate de input ou de estado não depende da
ordem dos nós na cena: a ordem mora em
`data/priority/transition_priority.tres` (623 antes de 236, compostos
antes dos normais) e `tools/validate_priority.gd` confere a tabela.

### Cancelamento

Cancelar é emendar um golpe no outro antes de ele terminar. As regras
combinam janela de fase (startup/active/recovery), tier, gatling
(leve → forte), self-cancel, hit-confirm, limite de special-cancels,
listas por resultado do contato (whiff/block/hit/neutral) e anti-loop de
golpes já usados na sequência. As exceções por golpe (cancelar no hit
mas não no block, por exemplo) são a **etapa 2, adiada pelo autor** para
quando o jogo estiver pronto, decidindo golpe a golpe; nenhuma exceção
está implementada. `tools/validate_cancel.gd` confere os dados de cancel
sem rodar o jogo.

### Frame data real e painel F11

Startup, active e recovery de cada golpe são números reais nos `.tres`,
contados em frames a 60 Hz; a animação só exibe. No treino, **F11** mostra
o golpe atual, a fase e o frame, startup/active/recovery (variante
close/far), hitstun/blockstun, vantagem on hit/on block medida e a
leitura dos mecanismos declarativos abaixo (whiff-lag, orçamento de
combo, cooldown, golpe condicional, status e armadura). É assim que se confere no
jogo o que cada campo dos dados está fazendo.

### Barra de energia S-Groove

A barra de medidor do rodapé é segmentada em 28 pontinhos que acendem um
a um conforme o medidor real enche (P1 da esquerda, P2 espelhado da
direita; cheia vira MAX dourado). É só o desenho, escolhido pelo autor
entre os grooves do Capcom vs SNK 2: encher atacando, defendendo e no
charge HK+HP e gastar no super continuam iguais. O super infinito com
vida baixa do S original não entrou.

### Stance de combate declarada

Stance é uma postura de combate com pool próprio de golpes: o personagem
declara as stances, os golpes permitidos em cada uma, os universais e os
estados neutros em que pode trocar. Golpe fora do pool é recusado sem
gastar medidor, e a stance entra no snapshot/hash/rollback. **Estado
atual:** Equilibrado e Zoner têm stance única `base` com todos os golpes;
não há input de troca nem lutador de stance ainda. Um lutador futuro
declara duas ou mais stances no `.tres`.

### Condições nomeadas com escopo

Condições como `no_chao`, `em_neutro`, `golpe_no_pool`, `medidor_cheio`,
`carga_pronta` e `tem_veneno` são declaradas nos dados do personagem, com
escopo global e sobrescrita local por stance. Pré-requisito só permite
(o gate lê e decide); avanço dispara sozinho (hoje, a aterrissagem).
Serve para regras novas lerem o estado por nome, sem código solto, e
`tools/validate_conditions.gd` acusa condição desconhecida ou
sombreamento não declarado.

### Mecanismos declarativos neutros ou desligados

Os seis mecanismos abaixo já estão implementados, testados e medidos,
mas com os valores reais **neutros/desligados nos 64 golpes atuais**:
hoje eles não mudam nada no jogo. Ligar cada um é decisão do autor,
golpe a golpe, idealmente no playtest.

- **Whiff-lag** (`whiff_recovery_multiplier`, padrão 1.0): errar o golpe
  (sem hit nem block) pode deixar a recovery mais longa, por exemplo
  1,5×, punindo golpe solto no vazio. Com contato, recovery normal.
- **Orçamento de combo no defensor** (`combo_budget_cost`, padrão 0;
  fatores padrão 1.0): apanhar em combo enche um medidor no defensor;
  se um novo combo/reset chegar antes de ele esvaziar, tira menos dano
  e afasta mais — no canto, quem recua é o atacante. Bloquear não
  enche. Não há botão de burst: foi a versão do autor, que rejeitou a
  fuga ativa.
- **Cooldown por golpe e grupo** (`cooldown_frames`, padrão 0;
  `cooldown_group`; `cooldown_start` = uso/contato/fim do projétil):
  depois de usar, o especial espera o tempo declarado, e as versões do
  mesmo grupo esperam juntas. Em cooldown, o golpe é recusado sem
  gastar medidor nem carga. Serve, por exemplo, para limitar spam de
  projétil sem enfraquecer o golpe.
- **Golpe condicional de uso limitado** (`conditional_trigger` vazio =
  desligado; gatilhos `counter`, `punish`, `whiffs_seguidos`;
  `conditional_uses_per_match` padrão 0): cumprida a condição no
  contato limpo, o golpe dispara uma versão fortalecida (mais dano
  e/ou launch para juggle), consumindo um uso da partida — persiste
  entre rounds. Block, whiff e trade não disparam.
- **Status temporário empilhável** (`status_id` vazio = desligado;
  `status_duration_frames` padrão 0; `status_clear_on_hit`): efeito que
  gruda no defensor por alguns segundos — `veneno` (dano por tick sem
  matar), `trava_movimento` (anda mais devagar) ou `dreno_medidor`
  (transfere medidor para o oponente). Até 3 ao mesmo tempo, reaplicar
  renova pela maior duração e acertar limpo pode limpar o status.
- **Janela de armadura por golpe** (`armor_start_frame`/
  `armor_end_frame` janela 0..0 e `armor_max_hits` padrão 0 =
  desligado; `armor_damage_multiplier` padrão 1.0; `armor_vs` vazio =
  `high,mid`; `armor_absorb_delay_frames` padrão 0): o que é — durante
  a janela de frames declarada do golpe, ele atravessa o hit de certos
  tipos tomando o dano, sem hitstun nem interrupção, e a transição do
  golpe continua, como o Power Crush do Tekken. Absorve até o número
  de hits declarado por execução do golpe; baixo fora dos tipos
  declarados e throw vencem, bloquear não consome armadura, trade
  absorve dos dois lados, projétil conta pelo nível dele e dano letal
  ainda nocauteia (KO não é absorvido). O atraso opcional congela o
  relógio do golpe após absorver. Como conferir: no treino, o **F11**
  mostra a janela, os tipos, os hits, o multiplicador e o atraso do
  golpe atual e os hits restantes do defensor; ligar num golpe é
  editar esses campos no `.tres` dele. Hoje está desligado nos 64
  golpes, aguardando decisão golpe a golpe (útil sobretudo para um
  grappler futuro).

### Determinismo e online com rollback

A simulação é determinística: relógio em frames, física própria em ponto
fixo (1px = 1024 subpixels, integração simultânea, pushbox simétrico,
detecção de caixas própria), hash de estado por frame, snapshot e
restauração da luta inteira e replay provado frame a frame. Sobre isso,
o online 1v1 usa rollback estilo GGPO: input delay padrão de 2 frames,
predição do input remoto, anel de snapshots, re-simulação quando a
predição erra e conferência de hash por frame confirmado (divergência é
reportada como desync, nunca silenciosa). Transporte UDP direto: na
seleção, **H** hospeda (porta padrão 7777) e **J** entra no IP:porta
configurado; configuração em `user://online.cfg` ou
`--online-host`/`--online-join=ip[:porta]`/`--online-delay=N`. Sem
lobby, matchmaking, espectadores, criptografia ou NAT traversal: host
atrás de roteador precisa liberar/redirecionar a porta UDP ou estar na
mesma rede. Provado em loopback e latência artificial; falta testar
entre duas máquinas reais.

### Treino e ferramentas

- **F1** treino, **F2** dummy (desligado/parado/bloqueando), **F3**
  reseta posições, **F4** liga/desliga a IA, **F7** dificuldade da IA.
- **F5/F6** grava e reproduz os inputs do dummy em loop, para treinar
  defesa e punição (só na sessão).
- **F9/F10** Combo Trials: checklist de sequências por personagem
  (3 por lutador), marcando cada golpe que conecta.
- **F11** frame meter e painel de frame data, como explicado acima.
- **B** autoria visual de caixas: congela o jogo e mostra hitbox e
  hurtbox sobre o sprite; `[`/`]` troca o golpe, Tab close/far, `,`/`.`
  anda frame, setas movem a hitbox (Ctrl = 5px), Shift+setas muda o
  tamanho, Enter grava no `.tres`, Esc/B cancela sem gravar. A hurtbox é
  por personagem e postura, mostrada mas não editada aqui.
- Salvar um `.tres` de golpe com o treino ligado recarrega os números na
  hora (hot-reload, só rodando pelo editor).
- **Harness de balanceamento** (`tools/run_balance.gd`): partidas
  IA×IA com seed fixa, matriz todos contra todos dos dois lados com
  intervalo de Wilson 95% e fingerprint da medição, e fuzz de inputs
  aleatórios checando invariantes. Medições com fingerprint diferente
  são versões diferentes do balanceamento e não devem ser somadas.
- **Validadores estáticos** (`tools/validate_*.gd`): conferem dados sem
  jogar — pacote de lutador e licenças, cancel, prioridade, stances,
  condições, whiff-lag, orçamento de combo, cooldown, golpe
  condicional, status e armadura. Rode ao criar lutador ou mudar dado
  declarativo.
- **Grafo de cancels + testador de combos existentes**
  (`tools/combo_graph.gd` e `tools/run_combo_tester.gd`, ideia do
  Framesmith adaptada): o grafo lê a configuração do CancelComponent,
  os golpes folha e os `.tres` com overrides e desenha as rotas
  golpe → golpe por resultado (whiff/block/hit/neutral), com a
  categoria da regra (tier/gatling/self), rotas mortas, golpes sem
  entrada por cancel e ciclos — mapa em
  [`docs/grafo-de-cancels.md`](docs/grafo-de-cancels.md) e
  [`docs/grafo-de-cancels.json`](docs/grafo-de-cancels.json). O
  testador executa as rotas executáveis na simulação real (caixas,
  física, hitstun e política de cancel de verdade; entra direto nos
  estados, sem motion/charge de input, cancel no frame mais cedo
  após o contato) e diagnostica elo a elo quais combos pegam e
  quais quebram, e por quê: personagem muito separado (faltaram
  Xpx pra hitbox encostar), perto demais (passou do defensor),
  passou por baixo em combo aéreo (hitbox por cima da hurtbox),
  sem ativação (terminou/pousou antes de ativar) ou conectou mas
  não é combo (defensor já livre). Relatório atual em
  [`docs/testador-de-combos.md`](docs/testador-de-combos.md):
  a 150px (aéreas a 220px de altura), 198 rotas executáveis de
  profundidade 2 por personagem — Equilibrado 157 combos de
  verdade, 2 sem combo e 39 quebradas; Zoner 172, 2 e 24 — mais
  varredura de distância do golpe de abertura, varredura de altura
  dos aéreos, os Combo Trials executados e amostra em block. Não
  cria combo novo nem exceção de cancel: é testador do que já
  existe hoje e mapa pra criar combos no futuro (a etapa 2 do
  cancel segue adiada). Regenere com os comandos na seção Testes.

### Pendências e decisões adiadas

- Outros 4 lutadores do blueprint, arte própria/licenciada no lugar dos
  sprites de referência, seleção de cenário e áudio.
- Online entre duas máquinas reais e, se o autor quiser, NAT/lobby.
- Cancel etapa 2 (exceções por golpe) adiado até o jogo ficar pronto;
  golpes médios fora, por decisão do autor; valores reais dos
  mecanismos neutros acima aguardando decisão golpe a golpe.
- Playtest humano de sensação (canto, jump-ins, anti-aéreo, assimetria
  de lado, barra S-Groove) ainda é o próximo veredito.

## Histórico detalhado do que entrou

Registro cronológico das entregas, com a medição de cada uma. As seções acima resumem o estado atual; aqui fica o porquê de cada número.

- Fase C concluída: nomes corrigidos (DimensionalFSM, Movement, ThrowHurtBox,
  ProximityBox) e pastas sem espaços.
- Fase D concluída: dados dos 34 golpes em `data/moves/*.tres` (classe
  `MoveData`); balancear é editar o `.tres` do golpe, sem tocar em código.
- Teste da Fase D passando: 5 checagens, 0 falhas.
- Fase E concluída: throw completo (super throw agarra, tira vida, derruba; throw normal de perto LK+HP com arquivo de dados próprio `normal_throw.tres`, dano 120, e tech no mesmo comando), guard/stun com teste (guard break, dizzy, recuperação), IA do oponente reescrita (F4 liga/desliga; aproxima de longe e às vezes usa hadouken, pune de perto, bloqueia) e treino ampliado (F1 liga, F2 alterna o dummy desligado/parado/bloqueando, F3 reseta posições).
- Comandos compostos finais: LP+LK dash, LK+HP throw/tech, LP+HK dodge, HK+HP charge de medidor segurando os dois.
- Hot-reload no treino: ao salvar um `.tres` de golpe no editor, o jogo reaplica os números nos dois lutadores em até meio segundo, sem reiniciar a cena, e mostra "MOVE DATA RECARREGADO" (funciona rodando pelo editor; no jogo exportado não recarrega, mas também não dá erro).
- Gravação do dummy no treino: F5 grava os inputs controlando o oponente (o Player1 fica parado; F5 de novo para) e F6 reproduz a sequência em loop, pra treinar defesa e punição. A gravação fica só na sessão — sair do treino apaga.
- Fase F (núcleo do blueprint do FightingChampion, projeto resgatado do Replit) concluída em 2026-12-11: segundo personagem, Zoner de charge (segurar trás→frente+soco solta o projétil; baixo→cima+chute é o anti-aéreo; counter-hit dá ×1,25 de dano (era ×1,5; pacote 3); o Zoner não solta 236/623 e o Equilibrado não solta charge), mistura de arquétipos Zoner/Grappler/Rushdown com triângulo de vantagem nos dados de cada personagem (no espelho o dano não muda; Zoner contra Equilibrado bate cerca de +6% (era +8,5%; pacote 3)), menu e seleção de personagem (tela de título, A/D escolhem, Enter luta, F8 volta pra seleção) e dificuldade da IA em níveis (F7 alterna Fácil/Normal/Difícil).
- Wall jump e air dash concluídos em 2026-12-11: air dash com LP+LK no ar, uma vez por pulo, na direção segurada; wall cling encostado na parede segurando em direção a ela (gruda por cerca de 0,4s deslizando devagar) e wall jump com cima + direção contrária, ricocheteando pra fora do canto.
- Frame meter e painel de frame data no treino concluídos em 2026-12-14: F11 liga/desliga no treino; o painel mostra nome do golpe, fase e frame atual, startup/active/recovery, hitstun/blockstun e vantagem on hit/on block medida na prática, com a barra de frames colorida por fase (startup ciano, active vermelho, recovery âmbar). Desde a etapa 2 do determinismo (2026-12-21) os `.tres` trazem o frame data real medido e o painel lê esses valores (variante close/far e spawn do projétil incluídos); a vantagem continua medida frame a frame no jogo real.
- Combo Trials no treino concluídos em 2026-12-12: F9 liga os trials e F10 pula pro próximo; o checklist na tela marca cada golpe que conecta e a tentativa reinicia se errar ou demorar. São 3 trials por personagem — Equilibrado: LP→LP→236, LP→HP→623 e LK→HK→214; Zoner: trials segurando a carga durante os normais e soltando o Blast/Flash.
- Rebinding de controles do P1 concluído em 2026-12-14 (ideia do Castagne): F12 na tela de seleção abre o painel pra remapear direções e LP/HP/LK/HK pra outra tecla ou botão de gamepad; conflito troca os bindings, R restaura o padrão (setas + A/D/S/Z) e a escolha fica salva em `user://key_bindings.cfg`, carregada ao abrir o jogo.
- Harness de balanceamento IA x IA + fuzz de inputs concluído em 2026-12-16 (ideia do Iron Verdict): ferramenta headless em `tools/run_balance.gd` que roda partidas CPU x CPU entre os personagens dos dois lados e mirrors, com seed fixa e relógio virtual (`SimClock`), e imprime win rate por matchup e por personagem; o modo fuzz injeta inputs aleatórios nos dois lutadores checando posição/HP/estado travado a cada frame. Não muda gameplay nem números.
- IA bloqueia projétil de longe desde 2026-12-16: quando um projétil do oponente vem em direção a ela, a IA segura pra trás com a chance do nível (Fácil 30%, Normal 60%, Difícil 85%) após um atraso de reação igual ao intervalo de decisão do nível (42/18/8 frames); antes ela só bloqueava ataque de perto e caminhava pra dentro de cada blast/hadouken. Nenhum número de balanceamento mudou.
- IA avança e pula entre projéteis desde 2026-12-16: da reação a projétil, uma fração vira pulo pra frente por cima dele (Fácil 10%, Normal 20%, Difícil 30% das reações; block continua majoritário e a queima-roupa ela bloqueia), e entre projéteis ela fecha distância com dash pra frente (LP+LK; chance Fácil 25%, Normal 55%, Difícil 85%) em vez de só caminhar e esperar o próximo blast — o Zoner da IA não avança de dash, mantém distância. No harness IA x IA (seed 12345, Difícil) o Zoner continua vencendo o Equilibrado, então o sinal de balanceamento fica pra decisão do autor; nenhum número mudou.
- Balanceamento do Zoner, pacote 2 aplicado em 2026-12-16 (decisão do autor): blast leve dano 70 → 65 (abaixo do limite de 70 que gera chip no block, então bloquear o leve não custa mais vida; o pesado continua dando chip) e recovery 0,18s → 0,22s. Pesado, velocidade, counter-hit e triângulo intactos. No harness IA x IA (seed 12345, Difícil) o Zoner continua vencendo o Equilibrado dos dois lados, mas os rounds alongaram (37,5s → 51,4s e 38,8s → 42,0s de média); pacotes 3 (counter/triângulo) e 1 (ritmo) aplicados em seguida.
- Balanceamento do Zoner, pacote 3 aplicado em 2026-12-16 (decisão do autor): counter-hit do Zoner 1,5× → 1,25× e peso do triângulo de arquétipos 0,5 → 0,35 (vantagem do Zoner sobre o Equilibrado +8,5% → cerca de +6%; espelho continua 1,0). Blast, hadouken, chip, IA e comandos intactos. No harness IA x IA (seed 12345, Difícil) o Zoner continua vencendo o Equilibrado dos dois lados, com rounds mais longos (51,4s → 61,4s e 42,0s → 57,9s de média); o pacote 1 foi aplicado em seguida.
- Balanceamento do Zoner, pacote 1 aplicado em 2026-12-16 (decisão do autor): só ritmo do blast — leve recovery 0,22s → 0,26s e velocidade 520 → 480; pesado recovery 0,28s → 0,36s e velocidade 720 → 680. Dano, counter, triângulo, chip, IA e comandos intactos. Com os três pacotes aplicados, no harness IA x IA (seed 12345, Difícil) o Zoner continua vencendo o Equilibrado dos dois lados (rounds de 61,4s → 56,3s e 57,9s → 54,6s de média; o ritmo mais lento não alongou mais os rounds). Próximo passo, se houver, é decisão maior do autor: revisar a identidade do Zoner, fortalecer o avanço da IA ou aceitar que o domínio na IA x IA não é o mesmo que no jogo humano.
- Balanceamento do Zoner, pacote 4 aplicado em 2026-12-16 (decisão do autor): vida máxima por personagem no `CharacterData` (`max_health` no .tres, aplicado em `Fighter.apply_character` preservando a fração de vida); Zoner 1.000 → 900, Equilibrado continua 1.000. Dano, ritmo, counter, triângulo, IA e comandos intactos. No harness IA x IA (seed 12345, Difícil) o Zoner continua vencendo o Equilibrado dos dois lados (rounds de 56,3s → 56,7s e 54,6s → 56,2s de média; mirror do Zoner 111,0s → 90,3s). Com os quatro pacotes aplicados e o placar sem virar, o gargalo passa a ser a IA do Equilibrado não converter aproximação em dano; fortalecer o avanço/pressão dela é o próximo candidato, decisão do autor.
- Avanço e pressão da IA fortalecidos em 2026-12-16 (decisão do autor, nenhum número de balanceamento mudou): a IA confirma combo no hit-confirm (leve → forte/Tatsumaki), tenta throw (LK+HP) contra quem bloqueia ou segura pra trás carregando, pune recovery de blast/flash ao alcance, pokeia baixo no alcance real em vez de whiffar em pé, emenda o dash de avanço segurando frente até virar corrida, pode atravessar o blast com dodge pra frente (LP+HK) ou atacar no jump-in, mantém pressão no knockdown/canto e não solta hadouken a queima-roupa (o 236 de longe agora espera o "frente" do avanço sair da janela do 623, senão saía shoryuken no lugar). Parâmetros por nível: pressão Fácil 20% / Normal 55% / Difícil 90%, throw 10/30/65%, dodge 5/15/45% das reações; o Zoner da IA de perto só pokeia leve ou recua pra carregar, sem virar pressionador. No harness IA x IA (seed 12345, Difícil, 4 partidas por confronto) o Equilibrado passou a vencer partidas como P1 (25% contra o Zoner; 12,5% no total sem mirrors) e os rounds caíram de ~56s pra ~25-28s de média; na seed 777 o Zoner ainda venceu todas as partidas, mas o Equilibrado venceu rounds dos dois lados. O Zoner continua favorito na IA x IA; o próximo passo, se houver, é decisão maior do autor (identidade do Zoner ou aceitar o domínio na IA x IA, que não é o mesmo que no jogo humano).
- Personalidade de CPU por personagem concluída em 2026-12-17 (ideia do 3D Fighter): parâmetros de estilo nos dados de cada lutador (`CharacterData`/`.tres` em `data/characters/` — distância preferida, agressividade, tendência a throw, tendência a punish e tendência a recuo), lidos pela IA do personagem que ela controla e combinados com o nível de dificuldade (personalidade = estilo, nível = competência; Fácil continua fraco mesmo agressivo). Equilibrado: distância 180px, agressividade 0,75, throw 0,7, punish 0,85, recuo 0,2 (pressionador moderado). Zoner: distância 560px, agressividade 0,3, throw 0,25, punish 0,55, recuo 0,85 (mantém distância e recua pra carregar, sem virar pressionador). Lutador novo do blueprint entra só preenchendo os dados, sem código novo na IA. Nenhum número de balanceamento mudou. No harness IA x IA (Difícil, 4 partidas por confronto) o placar virou nas duas seeds medidas: seed 12345 Equilibrado 12,5% → 62,5% sem mirrors (rounds contra o Zoner ~38-46s) e seed 777 Equilibrado 0% → 62,5%; o Zoner recuando mais e pressionando menos deu espaço pro Equilibrado converter a aproximação. É dado de IA x IA, não veredito humano.
- Resolução simultânea de hits (trade de verdade) corrigida em 2026-12-17 (decisão do autor, nenhum número de balanceamento mudou): antes, golpe simultâneo dos dois lados virava vitória limpa de quem processa primeiro no frame (P1), porque o primeiro callback de colisão já jogava o defensor pra Hurt e desligava a hitbox dele — no mirror do Equilibrado isso dava 95% pro P1 no harness. Agora os contatos detectados no frame são enfileirados com snapshot do defensor (`components/box/StrikeResolver.gd`) e resolvidos juntos no fim do frame: strike x strike troca dano (double KO = empate), strike limpo vence throw simultâneo, throw x throw vira tech dos dois, bloqueio é decidido pelo snapshot. No harness IA x IA (Difícil, 20 partidas por confronto, seeds 12345 e 777) o mirror do Equilibrado caiu pra 70% pro P1 no total das duas seeds (60% e 80%; resíduo de lado investigado e corrigido no item seguinte) e o confronto sem mirrors ficou Equilibrado 70% (56–24), porque o Equilibrado como P2 também passou a trocar de igual de perto (47,5% → 72,5% contra o Zoner). Ajuste fino no Zoner/personalidade só sobre esta medição nova, decisão do autor; é dado de IA x IA, não veredito humano.
- Offset simétrico das posturas corrigido em 2026-12-17 (decisão do autor, nenhum número de balanceamento mudou): a hurtbox/corpo tinham offset fixo de -3,9px em x sem espelhar pelo facing, então quem lutava pra direita tinha a hurtbox recuada e +8px de alcance efetivo em normais/throw (LP conectava a 158px pra direita x 150px pra esquerda) — era o resíduo de lado do mirror. Zerado o x de stand/crouch/air no PostureComponent e nas shapes da cena; alcance igualou (LP 154px, HP 175px, throw 142px dos dois lados, travado em teste). No harness IA x IA (Difícil, 20 partidas por confronto, seeds 12345 e 777) o mirror do Equilibrado caiu pra 57,5% pro P1 no total (23–17; 60% e 55%), perto do equilíbrio dentro do ruído da amostra, e o confronto sem mirrors ficou Equilibrado 65% (52–28; 72,5% e 57,5% por seed), rounds de ~40-45s. Ajuste fino no Zoner/personalidade só sobre esta medição nova, decisão do autor; é dado de IA x IA, não veredito humano.
- Ajuste fino do Zoner aplicado em 2026-12-18 (decisão do autor): vida máxima 900 → 950, desfazendo metade do pacote 4, que tinha sido decidido sob medição contaminada pelas assimetrias corrigidas em 2026-12-17. Equilibrado continua 1.000; blast, counter, triângulo, personalidade, comandos e demais números intactos. No harness IA x IA (Difícil, 20 partidas por confronto, seeds 12345 e 777) o confronto sem mirrors caiu de Equilibrado 65% (52–28) pra 55% (44–36; 57,5% e 52,5% por seed), rounds de ~42-46s, e o mirror do Equilibrado seguiu 57,5% pro P1 (23–17). Pelo critério combinado antes de medir (45–55% = equilíbrio), para por aí; é dado de IA x IA, não veredito humano.
- Validador de pacote de lutador em 2026-12-19 (ideia do Super Bash Folds, nenhum número de balanceamento mudou): cada lutador tem manifesto JSON em `data/characters/manifests/` declarando os assets que usa, com proveniência e licença por asset (arquivo ou pasta) e marca de referência temporária. `tools/validate_fighters.gd` confere manifesto de todo o roster, asset declarado existente, asset de mídia usado declarado, proveniência/licença preenchidas, sprite compartilhado entre lutadores e bloqueio de publicação/venda para referência temporária ou licença desconhecida (`--strict-publication` sai com código 2 se houver bloqueio). No estado atual ele passa sem erros, mas aponta 269 sprites compartilhados entre Equilibrado e Zoner (o Zoner publicado ainda usa o mesmo conjunto de sprites de referência) e bloqueios de publicação dos dois, porque os sprites de referência têm licença desconhecida — pacote válido para desenvolvimento, não publicável/vendável até entrar arte própria ou licenciada. Como adicionar lutador novo ao manifesto: `data/characters/manifests/README.md`.
- Intervalo de confiança e fingerprint no harness em 2026-12-18 (ideia do STICKBLADE ARENA, nenhum número de balanceamento mudou): o relatório do `tools/run_balance.gd` mostra cada win rate com intervalo de Wilson 95% (ex.: 55,0% [44,1%-65,4%] (44-36)) e um fingerprint da medição, hash dos parâmetros da rodada, dos `.tres` de golpes/personagens (vida, counter, personalidade), do peso do triângulo, da regra de chip e do nível de IA — medições com fingerprint diferente não devem ser somadas, porque são versões diferentes do balanceamento.
- Reaperto com brilho no shoryuken em 2026-12-19 (decisão do autor, nenhum número de balanceamento mudou): apertar de novo o mesmo botão de soco durante o golpe rearma só o brilho visual da carga, sem congelar o personagem, sem afundar/agachar o sprite, sem matar a subida no ar e sem mudar dano (LP 105, HP 140). Antes, o reaperto reativava a fase de carga: mash no chão derrubava a subida de 195px pra 42px (LP) e de 293px pra 35px (HP), e no ar zerava a velocidade vertical e caía pra FallState. A carga de verdade continua igual: segurar na fase inicial carrega (forte 1,5x com 1,2s, super 2,5x com 3s) e soltar lança; depois do release, reaperto é só visual, também nos outros golpes de carga (hadouken, tatsumaki, joudan), sem travar nenhum deles.
- Matriz completa automática no harness em 2026-12-19 (ideia do TOKKEN, nenhum número de balanceamento mudou): `--mode=matrix` descobre o roster automaticamente dos `.tres` em `data/characters/` (lutador novo entra só com o arquivo de dados, sem mudar código), roda todos contra todos dos dois lados incluindo mirrors — com os 6 lutadores do blueprint serão 36 confrontos direcionados — e entrega tabela-resumo por confronto com placar, win rate com intervalo de Wilson 95%, duração média do round, fingerprint da medição e sinalização dos confrontos fora da faixa de equilíbrio combinada de 45–55% (mirrors sinalizados à parte, como checagem de assimetria de lado). O modo `--mode=sim` continua igual.
- Autoria visual de hitbox/hurtbox por frame em 2026-12-20 (ideia do Fxll3n/FightEngine, nenhum número atual mudou): no treino, **B** congela o jogo e mostra a hitbox (vermelha) e a hurtbox (verde) sobre o sprite do P1, com golpe, variante close/far, animação e frame identificados. `[`/`]` troca o golpe, Tab alterna close/far, `,`/`.` avança e volta frame, setas movem a hitbox (Ctrl = passo de 5px), Shift+setas muda o tamanho, R desfaz o rascunho, Enter grava offset/tamanho de volta no `.tres` do golpe e Esc/B cancela sem gravar nada. Abrir, ajustar e cancelar não altera arquivo nenhum. Limite honesto: a hurtbox atual é por postura (stand/crouch/air), não por frame de golpe, então ela é mostrada mas não editada nem gravada; active/recovery/total mostrados são os do frame data real dos `.tres` (etapa 2 do determinismo), por variante close/far. Pra criar os 4 lutadores restantes: duplicar um `.tres` de golpe parecido, apontar o estado pra ele e ajustar a caixa vendo o sprite, em vez de chutar número.
- Cancel por resultado, etapa 1, em 2026-12-20 (ideia do Castagne, nenhum número de balanceamento mudou): o `CancelComponent` agora decide também pelo resultado do contato, com listas separadas whiff/block/hit/neutral dizendo quais categorias de regra valem em cada resultado, e registra os golpes já usados na sequência, bloqueando repetir um deles fora do self-cancel permitido (anti-loop sem depender só do limite de special-cancels). As listas padrão reproduzem exatamente as regras anteriores (tier, janela de fase, gatling, self-cancel, hit-confirm e limite de special-cancels): matriz seed 12345 antes e depois idêntica, Balanced 57,5% (23–17) sem mirrors, mesmo fingerprint. Exceções por golpe (cancela no hit mas não no block, cancel no whiff) são etapa 2: decisão do autor em 2026-12-21 de adiar pra quando o jogo estiver pronto, aí ele decide golpe a golpe quais cancels fogem da regra; nenhuma exceção implementada por enquanto.
- Validador estático dos dados de cancel em 2026-12-20 (ideia da comparação de FSMs, NSGo framedata e Klotho, nenhum comportamento mudou): `tools/validate_cancel.gd`, no padrão do validador de pacote, só lê dado e confere listas whiff/block/hit/neutral, categorias, janela de fase, tiers e frames dos 33 golpes folha, destinos de cancel declarados (etapa 2: destino inexistente, janela fora do golpe e cancel impossível pelo tier viram erro), loops que o anti-loop não cobre e `move_data_overrides` de cada personagem. No estado atual passa sem erros, com 2 avisos reais de rapid fire (self-cancel do LP em pé e agachado, loop intencional fora do anti-loop) e nota de limite: sem destinos declarados por golpe (derivados das regras). Desde a etapa 2 do determinismo ele também exige frame data real em todo golpe folha (active+recovery zerado ou variante close sem frames próprios vira erro, inclusive nos overrides de personagem). Rode ao criar lutador novo ou exceção da etapa 2, antes de jogar.
- Determinismo etapas 0+1 em 2026-12-21 (ideia do DARKLINGS, nenhum número de balanceamento mudou): hash de estado por frame (`components/game/StateHash.gd` — posição, velocidade, HP, barras, facing, estado da FSM, projéteis; cosmético fora) com replay provado em teste: partida IA x IA gravada pelos inputs (8.939 frames) re-simulada duas vezes com hash idêntico frame a frame, e o mesmo com os lados trocados (6.506 frames). Vazamentos de tick fechados: projétil anda no tick de física (não no delta variável do render), `SimClock` deriva do contador de frames de física também no jogo normal (sem relógio de parede; durações das janelas de input preservadas), transições de round/intro do MatchManager contadas em frames (sem `create_timer`; o slow-mo do K.O. via `Engine.time_scale` saiu, porque escalava o delta da física — a pausa do K.O. continua, em frames), timer do round e regen/hot-reload/trials do treino no tick de física, e RNG cosmético (shake de câmera, spark de VFX) com gerador próprio isolado do global. Achado honesto: espelhar a partida frame a frame não fecha — a ordem de processamento (Player1 antes de Opponent no `move_and_slide` + pushbox) quebra a simetria em ~0,5px no primeiro contato encostado; isso é território da etapa 4 (física própria). Na matriz seed 12345 o placar andou de Balanced 57,5% (23–17) pra 55,0% (22–18) sem mirrors, mesmo fingerprint; diagnóstico A/B no mirror do Zoner (11–9 antes, 6–14 depois, 12–8 revertendo só o projétil pro render) mostra que a causa é o projétil no tick de física conectando um frame antes — timing correto de simulação, sem compensação em número de balanceamento, e o placar novo cai dentro da faixa combinada de 45–55%. Etapas seguintes: frame data real nos `.tres` (2, concluída no item abaixo) e snapshot/restauração (3).
- Determinismo etapa 2 em 2026-12-21 (ideia do DARKLINGS, nenhum número de balanceamento mudou): frame data real nos `.tres` — `active_frames`/`recovery_frames` de todo golpe folha medidos da animação quando ela era o relógio (startup 3; corpo a corpo com hitbox ativa até o último frame, recovery 0; variante close/far com frames próprios; projétil com `spawn_tick` 31 e o antigo `recovery_time` em segundos convertido pros frames que o timer realmente consumia: 0,25s/0,26s = 16f, 0,35s/0,36s = 22f). A animação virou só exibição: spawn, fim de golpe, pausa de carga (`charge_pause_tick`) e freeze de viagem do joudan (`travel_pause_clock`) são contagem de frames, e o relógio do golpe reproduz os ticks em que a animação avançaria — inclusive segurar o botão antes da pausa engajar (atrasa o launch, não o fim), o tick extra que o sprite ganhava no fim do hitstop com a FSM ainda congelada e o reinício da animação quando o hitstop começava no tick em que ela já tinha acabado (o golpe durava outra animação inteira, hitbox ativa incluída). Exceções documentadas no `MoveData`: shoryuken/flash encerram pela física (descida/pouso), com total nominal medido no `.tres` pro painel/validador; o relógio do joudan (53f) exclui o freeze de viagem, cuja duração de parede varia com distância/parede; `.tres` de FSM pai seguem zerados por não serem golpes. Equivalência provada: medição de todos os golpes (close/far/ar/carga) idêntica antes/depois, partida IA x IA seed 12345 com snapshot/hash idêntico frame a frame nos 8.939 frames, matriz seed 12345 com o mesmo placar da baseline (Balanced 55,0% (22–18) sem mirrors; fingerprint novo, porque ele hasheia o conteúdo dos `.tres`), replay/hash do teste de determinismo intactos e fuzz de 36.000 frames sem violação. Etapa 3 (snapshot/restauração) concluída no item abaixo, uma de cada vez e medida.
- Determinismo etapa 3 em 2026-12-21 (ideia do DARKLINGS, nenhum número de balanceamento mudou): snapshot e restauração do estado completo da luta (`components/game/StateSnapshot.gd`) — `capture(MatchManager)` devolve um Dictionary serializável (tipos simples, ~580 KB via `var_to_bytes` na partida de teste) e `restore(MatchManager, snapshot)` volta a luta praquele frame, quantas vezes for, sem mutar o snapshot. Entra tudo que define a simulação: lutadores (posição/velocidade/on_floor, HP, barras meter/guard/stun, facing, postura/geometria dos colliders, FSM ativa e contadores de todos os estados, relógio/charge do golpe, hitbox ativa e quem já acertou, invuln, hitstop, combo scaling, cancel usados/resultado, buffer/histórico/charge de input, sprite com animação/frame/tocando-ou-pausado), projéteis vivos recriados da cena (posição/dono/dano/hitstun/knockback), MatchManager (fase/round/vitórias/timer, treino, dummy, trials), fila de contatos do StrikeResolver, `SimClock` (virtual ou offset no jogo normal) e IA interna/externa com estado do RNG. Pra isso as sequências temporizadas do MatchManager (intro 42f, pausa do K.O. 36+96f, revive do treino 72f) deixaram de ser corrotinas com `await` — cujo estado não dá pra fotografar — e viraram contadores explícitos tickados no sinal `physics_frame` (o ponto em que a corrotina retomava), reproduzindo o timing antigo (partida seed 12345: mesmos 8.939 frames, vencedor e HP; matriz seed 12345 idêntica à baseline, Balanced 55,0% (22–18) sem mirrors e mirror do Zoner 6–14; só o hash lido no tick em que o novo round começa já mostra a intro, 2 registros por partida de 3 rounds). Pares de Area2D já sobrepostos no snapshot não geram `area_entered` duplicado na restauração (supressão curta por par no StrikeResolver). Fora do snapshot, só cosmético: câmera/shake, HUD/banner, ghosts/sparks e tweens de flash (mortos na restauração). Prova em `tests/test_snapshot.gd`: IA x IA seed 12345, snapshot no frame 300, continua até 600; restaura e re-simula com a IA viva até 600 com hash idêntico frame a frame, duas vezes do mesmo snapshot (segunda de cópia serializada), mais cenários forçados de projétil vivo em recovery, hitstop, pausa de carga, intro e revive. É a base de rewind de treino e de rollback (Fase G, adiada): rewind no treino fica proposto, sem tecla inventada — falta decidir o comando e o custo de guardar snapshots em anel (~580 KB cada pede delta/poda antes de virar recurso de todo frame).
- Determinismo etapa 4 em 2026-12-21 (ideia do DARKLINGS, online virou meta e nenhum número de balanceamento mudou): física própria em ponto fixo (`components/game/SimPhysics.gd`, 1px = 1024 subpixels) substituindo o núcleo de física da engine — sem corpo físico, slide, áreas ou shapes decidindo gameplay. Posição/velocidade autoritativas dos lutadores e projéteis em inteiro (`Fighter.sim_pos/sim_vel`, projétil idem; o nó `Node2D` é só exibição), integração manual a 60 Hz com resto acumulado por eixo (divisão truncada pra zero, função ímpar: espelhar nega o passo exato), os dois lutadores integrados ao mesmo tempo depois de decidirem, pushbox simétrico uma vez por tick (metade/metade, canto transfere o resto, quem cai na cabeça do outro escorrega sozinho), chão/paredes como planos da arena com a AABB do corpo por postura (repouso na geometria exata; a engine parava ~0,07px antes pelo safe margin) e detecção própria de caixas: hitbox/hurtbox/throw/proximity como AABB inteiras (borda encostada não conta), projétil com o círculo dele em teste círculo-AABB inteiro e clash círculo-círculo, entered/exited por diff do conjunto de pares entre ticks. O atraso de 1 tick que ligar/desligar a shape tinha na engine foi reproduzido (estado de detecção das caixas capturado no início do tick): sem isso o golpe corpo a corpo conectava 1 frame antes e a matriz andava pra Balanced 67,5% (27–13); com o timing preservado (A/B: LP a 140px acerta no frame 4 antes e depois, projétil a 500px no 60, walk no canto e ápice do pulo iguais), a matriz seed 12345 ficou Balanced 57,5% (23–17) sem mirrors contra 55,0% (22–18) da baseline — uma partida em 40, intervalo de Wilson [42,2%–71,5%] incluindo a baseline, sem compensação em balanceamento; o resíduo vem da integração simultânea/pushbox simétrico/facing pós-integração, que são o ponto da etapa. Espelho fechou: partida mirror gravada pelos inputs (2.758 frames) re-simulada com inputs espelhados e lados trocados com hash espelhado idêntico frame a frame e vitórias trocadas (2–0 → 0–2), fechando a assimetria de ~0,5px da etapa 0+1. Replay/hash e snapshot/restauração continuam provados (snapshot versão 2, overlaps e estados de detecção do SimPhysics no lugar dos pares de área; ~560 KB na prova central; dois bugs pré-existentes do restore expostos pelo cenário novo foram corrigidos: array tipado do histórico de inputs não restaurava e curva restaurada sem bake/com clamp achatava o arranque do dash). Limites honestos: constantes autoradas continuam float nos `.tres`/cena e são quantizadas na borda, o multiplicador da curva de pulo ainda é amostrado em float antes de quantizar o incremento, barras/timer seguem float e animação/câmera/VFX são cosméticos fora do núcleo. Etapa 5 (rollback online) é a seguinte, sobre esta base: falta transporte/predição/re-simulação com inputs remotos e o custo do snapshot pede delta/poda pro anel.
- Determinismo etapa 5 em 2026-12-21 (ideia do DARKLINGS, online como meta e nenhum número de balanceamento mudou): rollback online 1v1. Núcleo desacoplado do transporte (`components/game/RollbackSession.gd`): input de frame como bitmask de 8 bits (4 direções + 4 botões, just pressed/released derivados do frame anterior com semântica de teclado), input delay configurável (padrão 2 frames; os primeiros frames são neutros dos dois lados por protocolo), predição do remoto repetindo o último input conhecido, anel de snapshots com janela de 16 frames e poda (span não confirmado no limite = stall, o jogo espera em vez de divergir), re-simulação ao chegar input real divergente da predição e conferência de hash por frame confirmado entre os pares (divergência = desync detectado, reportado e sessão travada, nunca silencioso). Em sessão quem avança a simulação é o passo manual da sessão, replicando o tick de física da engine na mesma ordem (sequências do MatchManager e begin do SimPhysics, `_physics_process` dos nós da luta, flush de fim de frame com StrikeResolver/KO/invuln do throw); equivalência provada com a mesma sequência de inputs e hash idêntico frame a frame por 1.000 frames contra o tick da engine. O snapshot serializável da etapa 3 custava ~81 ms de captura e ~18 ms de restauração medidos (inviável a 60 fps), então o anel usa snapshot rápido próprio (`components/game/RollbackSnapshot.gd`, só dentro do processo): estrutura cacheada, só variáveis de runtime + exports mutados em luta, delta contra a captura anterior — capture ~2,6–2,9 ms, restore ~2,2 ms e passo ~0,6 ms médios medidos nesta máquina; rollback de profundidade 6 re-simula ~6×(passo+capture) ≈ 20 ms de pico, então latência alta ainda pode dar um engasgo visual, sem divergir. Transporte (`components/game/OnlineMatch.gd`): UDP direto IPv4 (`PacketPeerUDP`), sem conta nem servidor externo — na seleção, **H** hospeda na porta configurada (padrão 7777, personagem escolhido vira P1) e **J** entra no IP:porta configurado (personagem vira P2, jogando com os controles do P1); Esc cancela/sai; configuração em `user://online.cfg` (`[online]` ip, porta, input_delay) ou argumentos `--online-host[=porta]`, `--online-join=ip[:porta]`, `--online-delay=N`. Pacote de input leva redundância dos últimos 12 inputs + hash do maior frame confirmado. Provas em `tests/test_rollback.gd` (28 checagens): passo manual == engine, dois pares lógicos trocando pacotes com latência artificial de 6–10 frames com jitter e delay 2 convergindo pro mesmo hash confirmado em todos os frames e igual à referência lockstep sem latência (32/44 rollbacks, profundidade máxima 6), input delay respeitado, stall além da janela retomando sem desync, desync injetado via hash adulterado detectado, e transporte real em loopback UDP 127.0.0.1 (handshake host/guest e 420 frames confirmados com hash igual). Limites honestos: online entre máquinas diferentes não foi testado — sem NAT traversal (host atrás de roteador precisa liberar/redirecionar a porta UDP ou mesma rede), sem lobby/matchmaking/espectadores, sem criptografia/autenticação (desync detecta divergência, não trapaça), IPv4 apenas, e a sensação com latência real ainda precisa de confirmação jogando. Offline não passa por esse caminho: suíte, fuzz e matriz intactos.
- Prompts dinâmicos por dispositivo em 2026-12-21 (ideia do DARKLINGS, só exibição, nenhum número de balanceamento mudou): as telas mostram a tecla/botão que está ligado de verdade a cada ação do P1 (`components/input/InputPrompts.gd` lendo o rebinding F12), com o rótulo do último dispositivo usado (teclado ou controle) atualizando ao vivo ao apertar tecla, botão ou eixo fora da zona morta. Superfícies: banner de seleção (esquerda/direita do binding real, e navegar na seleção pelo botão ligado funciona; ENTER, H/J do online e F1–F12 seguem teclas fixas de menu, não remapeáveis), linha de prompts do P1 no rodapé do HUD, painel de comandos F2, linha de botões no checklist dos Combo Trials e painel F12 (com o último dispositivo e nome legível do botão, ex. "Gamepad Botao X (2)"). Como cada ação tem um binding só (tecla ou botão), se o último dispositivo não é o do binding o prompt mostra o binding real com prefixo ("Teclado: Q" usando o controle, "Controle: Botao X (2)" usando o teclado) — nunca vazio nem tecla que não dispara a ação; ação sem binding mostra "(sem tecla/botao)". Limite honesto: rótulo de botão é genérico tipo Xbox com o número junto, sem ícone por modelo de controle.
- Prioridade de transição declarada em dados em 2026-12-22 (ideia do SunForce, nenhum comportamento nem número de balanceamento mudou): quem vence um empate não depende mais da ordem dos filhos na cena. A ordem mora em `data/priority/transition_priority.tres` (`TransitionPriorityData`): `move_order` é a ordem de avaliação dos 16 moves no `InputBuffer` (ZonerFlashMove na frente, JumpMove em seguida, 623/ShoryukenMove antes de 236/HadoukenMove, compostos antes dos normais — reproduzindo a ordem efetiva anterior, incluindo as exceções que eram forçadas no código) e `state_order` é o desempate do roteador dimensional entre irmãos com o mesmo score (68 estados, na ordem anterior). `tools/validate_priority.gd` confere a tabela contra a cena (move/estado sem declaração, duplicado ou nome inexistente = erro; empate dimensional entre irmãos vira nota com o desempate declarado — hoje 1 nota, AttackStateMachine × KnockdownFSM). Adicionar move/estado novo = declarar o nome no `.tres` na posição desejada e rodar o validador. Equivalência provada: matriz seed 12345 antes e depois idêntica em todos os confrontos (Balanced 57,5% (23–17) sem mirrors, mesmo fingerprint `157dd8bead513a8b`), suíte e fuzz verdes. Sem licença no SunForce: ideia reimplementada, nada copiado.
- Correção dos deslocamentos óbvios das hitboxes em 2026-12-22 (decisão do autor, a partir de auditoria das caixas de um sprite de referência local convertido para pixels do jogo; nenhum sprite de referência entrou no repositório): só o centro Y de 7 golpes mudou nos `.tres`, com tamanho e borda de alcance preservados — HP/LK/HK aéreos sobem para o membro (estavam 88–153px abaixo), LK/HK agachados descem para o pé/perna e HP agachado e LP aéreo ganham caixa própria no lugar da genérica do `MoveData` (o HP agachado, com duas fases na referência e uma caixa só no jogo, fica com o centro entre as fases). Os centros da auditoria incluíam o deslocamento de exibição do sprite por postura; aplicar esse deslocamento também na hitbox punha os chutes agachados abaixo do chão, sem sobrepor hurtbox de oponente no chão (matriz foi a Balanced 97,5% (39–1)), então os valores finais são os centros da auditoria menos o deslocamento de postura, com o pé no chão nas coordenadas de gameplay. Medição: matriz seed 12345 Balanced 57,5% [42,2%–71,5%] (23–17) sem mirrors antes e 60,0% [44,6%–73,7%] (24–16) depois — uma partida em 40, intervalo incluindo a baseline e 50%, sem compensação em balanceamento; fingerprint novo `7b9c3cd958920483`, porque ele hasheia os `.tres`. Pacote de alcance do sprite, janela ativa longa e hurtbox por postura continuam decisões futuras, não entraram aqui.
- Fase 2 das caixas em 2026-12-22 (decisão do autor, referência visual local convertida; nenhum sprite de referência entrou no repositório): normais em pé perto/longe com centro Y e altura da caixa de referência, mantendo largura e borda direita de alcance atuais — leitura visual sem buff de alcance (LP perto 45×35→45×114 em y −108, LP longe 60×38→60×54 em y −116, HP perto 70×60→70×98 em y −136 tocando as duas fases da referência, HP longe 85×60→85×82 em y −127, LK perto 65×48→65×82 em y 27, LK longe 85×50→85×79 em y 19, HK perto 75×55→75×158 em y −61, HK longe 95×55→95×120 em y −42). Medição: matriz seed 12345 Balanced 60,0% [44,6%–73,7%] (24–16) sem mirrors antes e 57,5% [42,2%–71,5%] (23–17) depois, fingerprint `d1d9d3c218650ff2`; sem compensação em balanceamento. Pacote de alcance do sprite, janela ativa e hurtbox por postura são as fases seguintes.
- Fase 3 das caixas em 2026-12-22 (decisão do autor, referência visual local convertida; nenhum sprite de referência entrou no repositório): pacote de alcance da referência nos normais em pé/agachados/aéreos (ex.: HK longe borda 162,5→283, LP longe 120→191, HP longe 147,5→213,5, LK perto 107,5→214, sweep 167,5→216,5) junto de janela ativa curta a partir dos ticks ativos da referência, com total de cada golpe preservado (startup 3 + active + recovery). Diagnóstico medido: matriz seed 12345 Balanced 57,5% [42,2%–71,5%] (23–17) antes e fora da faixa 45–55% em todas as janelas testadas — ticks da referência 35,0% (14–26), dobro 35,0% (14–26), quádruplo 37,5% [24,2%–53,0%] (15–25, fingerprint `2666ed36ec447862`, publicado por ser o mais perto) e mínimo de 1f 32,5% (13–27); rounds caíram de ~40s para ~19s. O alcance maior favorece quem joga de longe com os mesmos normais compartilhados, e compensar só na janela ativa não trouxe de volta pra faixa; nenhuma compensação em dano/HP/personalidade foi feita. Fase 4 confirmada por teste: divekick e throw intactos. O autor aceitou o alcance da referência mesmo com o Zoner mais forte no AI×AI e mandou seguir. Fase 5 das caixas em 2026-12-22: hurtbox por postura desacoplada do corpo/pushbox (chao, parede e empurrao intactos), alinhada a referência convertida sem o deslocamento visual de postura, centro x=0 simetrico e fundo limitado ao chao — em pe (0,-27) 125x314 (largura mantida, fase 4), agachada (0,31.125) 125x197.75, aerea (0,-89.75) 144x265; hurtbox no membro estendido continua fora. Matriz seed 12345: Balanced 37,5% [24,2%–53,0%] (15–25) antes e 32,5% [20,1%–48,0%] (13–27) depois, sem compensacao em dano/HP/personalidade/janela ativa; o fingerprint nao muda (`2666ed36ec447862`) porque hasheia os .tres, nao a cena. Balanceamento com o alcance novo fica como esta ate playtest ou nova decisao do autor.
- Deslocamentos obvios do SHINRYU 2.0 em 2026-12-22 (decisao do autor; o pacote foi confirmado pixel a pixel como o mesmo conjunto de sprites do Balanced, 2.803/2.803 arquivos, e nenhum sprite novo entrou no repositorio): overrides do Balanced (`data/moves/balanced_*.tres` via `move_data_overrides`) com centro/altura acompanhando o sprite do Ryu e borda de alcance preservada — HP perto desce do upper do Ken pro soco baixo, LP aereo sobe pro punho, HP aereo desce, LK aereo perde a altura exagerada e LK/HK agachados sobem pra perna. Sem pacote de alcance, sem especiais, sem hurtbox e sem janela ativa nova; dano, frame data, cancel e personalidade identicos ao compartilhado e Zoner/Ken intacto. Medicao: matriz seed 12345 Balanced 32,5% [20,1%–48,0%] (13–27) sem mirrors antes e 27,5% [16,1%–42,8%] (11–29) depois, fingerprint `5be9d8b521dc299b`; duas partidas em 40, intervalo incluindo a baseline, sem compensacao em balanceamento. Fases restantes do Ryu aguardavam decisao do autor.
- Fase 2 das caixas do Ryu em 2026-12-23 (decisao do autor, resto das fases uma de cada vez): normais em pe do Balanced com centro Y/altura do SHINRYU 2.0, largura e borda de alcance preservadas, via overrides (LP perto y -113 altura 126, LP longe y -113 altura 60, HP longe y -121 altura 63, LK perto y 20 altura 147, LK longe y -32 altura 72, HK longe y -124 altura 171; HP perto ja deslocado; HK perto mantido porque a cena usa o grupo 245 sem acao no AIR, sem inventar caixa). Dano/frame/cancel/janela identicos, Zoner/Ken intacto. Matriz seed 12345 identica a baseline em todos os confrontos: Balanced 27,5% [16,1%-42,8%] (11-29), fingerprint `431d380b8cb21c6a`. Pacote de alcance, especiais e hurtbox sao as fases seguintes.
- Fase 3 das caixas do Ryu em 2026-12-23: pacote de alcance do SHINRYU 2.0 nos overrides do Balanced (normais em pe/agachados/aereos; LK longe borda 164->282,5, HK longe 283->240,5, sweep 216,5->254, HK aereo 177->227,5) com janela ativa perto dos ticks da referencia (3-9f na maioria; LK aereo mantem 12f porque a referencia fica ativa em loop; HK perto mantido sem acao 245) e total de cada golpe preservado. Dano/cancel identicos, Zoner/Ken intacto. Matriz seed 12345: Balanced 27,5% [16,1%-42,8%] (11-29) antes e 32,5% [20,1%-48,0%] (13-27) depois, fingerprint `a9d6782b4a77bba9`; por confronto, Balanced de P1 foi a 10-10 e de P2 caiu pra 3-17, assimetria de lado a observar no playtest, sem compensacao em dano/HP/personalidade. Especiais e hurtbox sao as fases seguintes.
- Fase 4 das caixas do Ryu em 2026-12-23: especiais do Balanced via overrides — shoryuken caixa unica (centro da referencia, altura da uniao cortada pela metade: 129x260, ativo 13/22f), tatsumaki uniao da referencia nas tres posturas (leve 264x150 borda 261, pesado 227x213 borda 242,5), joudan pela acao 1302 (217x150 borda 256,5), divekick e throw mantendo a caixa atual sem importar a acao 645 nem a coluna de grab, so janela ativa curta (6f/4f). Janela ativa dos golpes de viagem (tatsumaki/joudan) mantida, porque o deslocamento vive na fase ativa e encurtar mudaria a distancia, nao so a caixa. Total/dano/cancel preservados, Zoner intacto. Matriz seed 12345 identica a fase 3 em todos os confrontos: Balanced 32,5% [20,1%-48,0%] (13-27), fingerprint `7b7816763dc5a4cd`. Hurtbox por postura e a fase seguinte.
- Fase 5 das caixas do Ryu em 2026-12-23: hurtbox por personagem via CharacterData (campos hurt_*; ZERO volta pros valores da cena) — Balanced acompanha o SHINRYU 2.0 (em pe 166x315 centro (0,-27,5), agachada 148x195 centro (0,32,5), aerea 114x231 centro (0,-89,75), fundo no chao) e Zoner mantem a referencia anterior (125x314, 125x197,75, 144x265). Corpo/pushbox, chao, parede e throw box intactos; hurtbox no membro estendido continua fora. Matriz seed 12345: Balanced 32,5% [20,1%-48,0%] (13-27) antes e 35,0% [22,1%-50,5%] (14-26) depois, fingerprint `935b75fac624a9d8`; mirror do Balanced fechou 10-10, Balanced de P1 10-10 e de P2 4-16, assimetria de lado continua a observar no playtest, sem compensacao. Com isso as fases de caixas do Ryu estao fechadas; balanceamento fica como esta ate playtest ou nova decisao do autor.
- Alinhamento visual dos sprites em 2026-12-23: offset Y de display por personagem/postura/animacao via CharacterData (sprite_y_stand/crouch/air + sprite_anim_y_offsets "postura:animacao", aplicado em AnimatedSprite2D.offset pelo PostureComponent ao trocar de postura/animacao; cosmetico, fora de caixa/fisica/hash). Medido: sprite vazava abaixo do chao (y=130) +18px em pe e +20 agachado, ataques no chao ate +80 (tatsumaki agachado). Balanced e Zoner publicado (mesmo conjunto Shin Ryu): stand -18, crouch -20, air 0, extras hk_far/meter_charge -2, hk_crouch -6, tatsumaki agachado -60, hadouken agachado -48, fall -30, joudan aereo -20; pior fundo depois ~130 em pe/agachado/ataques no chao. Junto, fundo da hitbox do LK agachado e do sweep compartilhados (Zoner; Balanced tem override proprio) cortado em y=130 (LK (157,123) 114x66 -> (157,110) 114x40; sweep (154,111) 125x85 -> (154,99,25) 125x61,5), topo/borda/dano/janela preservados. Matriz seed 12345 identica em todos os confrontos: Balanced 35,0% [22,1%-50,5%] (14-26) antes e depois, fingerprint nova `b708ebfa0d84d687` (hasheia os .tres cortados).
- Cobertura da hurtbox em 2026-12-23: auditoria contra o sprite renderizado (frame do meio, offset visual corrigido) achou em pe/agachado sem sobra exagerada e fundo exato no chao, mas a hurtbox aerea deslocada pra cima nos dois (64px de sobra acima da cabeca, pernas fora 118px no Balanced e 28px no Zoner). Recentralizacao aprovada: Balanced aerea 114x231 centro (0,-89,75) -> (0,-2), agachada 148x195 centro (0,32,5) -> 160x205 centro (0,27,5); Zoner aerea 144x265 centro (0,-89,75) -> 130x240 centro (0,-42), agachada 125x197,75 centro (0,31,125) -> 125x213 centro (0,23,5); em pe, corpo/pushbox, throw, hitboxes, dano, frame data, cancel e offset visual intactos, fundo agachado continua y=130. Criterio travado em teste: sobra vazia <=15px em pe/agachado, topo aereo <=25px e centro Y aereo perto do sprite. Matriz seed 12345: Balanced 35,0% [22,1%-50,5%] (14-26) antes e depois, fingerprint `c80c4a74342d97c0`; confrontos sem mirror identicos (Balanced P1 10-10, Zoner P1 16-4), mirrors moveram uma partida cada (Balanced 10-10 -> 9-11, Zoner 8-12 -> 9-11), sem compensacao em balanceamento.
- Barra de energia estilo S-Groove em 2026-12-23 (escolha do autor entre os seis grooves do Capcom vs SNK 2, pelos pontinhos que vao enchendo): o meter do rodape virou barra segmentada POW com 28 pontinhos roxos que acendem um a um conforme o meter real enche (P1 da esquerda, P2 espelhado da direita, segmento parcial proporcional, cheia vira MAX destacado com borda e rotulo dourados), desenhada com formas proprias no FightHUD, sem sprite de terceiro. So o desenho mudou: mecanica do meter intacta (enche atacando e no charge HK+HP, super gasta o mesmo), dano/custo/charge/balanceamento intactos, e o super infinito com vida baixa do S original nao entrou (decisao futura do autor). Matriz seed 12345 identica antes e depois: Balanced 35,0% [22,1%-50,5%] (14-26) sem mirrors, mesmo fingerprint c80c4a74342d97c0.
- Dimensao de stance de combate declarada em dados em 2026-12-23 (ideia do Black Trigram, pesquisa diaria; stance como dimensao de primeira classe): o CharacterData declara as stances do personagem, o pool de golpes folha permitido em cada uma, golpes universais e os estados neutros em que a troca e permitida (`initial_stance`, `stances`, `stance_universal_moves`, `stance_switch_states`); a engine recusa golpe fora do pool da stance atual no gate de cancel e em transicao direta (sem gastar meter nem entrar em ataque) e recusa troca em ataque/hitstun/blockstun/K.O.; a stance atual entra no snapshot/restore, no StateHash e portanto no rollback, volta pra inicial no reset de round e aparece no debug overlay. `tools/validate_stances.gd` confere a declaracao contra a cena (stance inicial inexistente, golpe fantasma no pool, stance vazia, golpe fora de qualquer pool e estado de troca inexistente sao erro). Balanced e Zoner declaram stance unica "base" com os 33 golpes folha atuais, sem input novo de troca, golpe, personagem, dano ou balanceamento novo: comportamento identico, matriz seed 12345 com os mesmos confrontos (Balanced 35,0% [22,1%-50,5%] (14-26) sem mirrors; fingerprint muda porque hasheia os .tres de personagem, que ganharam a declaracao). Um lutador futuro de postura declara duas ou mais stances no .tres e nasce sem codigo novo na FSM; o input de troca e decisao futura do autor.
- Registro de condicoes nomeadas com escopo em 2026-12-24 (ideia do Fray, pesquisa diaria; condicoes nomeadas com escopo global/local e pre-requisito separado de avanco): o CharacterData declara as condicoes do personagem (`conditions` = escopo global: no_chao, em_neutro, pode_trocar_stance, golpe_no_pool, medidor_cheio, carga_pronta; `stance_condition_overrides` = sobrescrita local por stance, so com `override: true` declarado; `condition_usage` separa pre-requisito, que so permite e o gate le, de avanco, que dispara sozinho no tick — hoje a aterrissagem do FallState pelo avanco no_chao). Inversao (`not`) e referencia explicita ao global (`global`) suportadas; `tools/validate_conditions.gd` acusa fonte invalida, condicao desconhecida no uso/referencia, duplicada no uso, sombreamento nao declarado e sobrescrita em stance/condicao inexistente. Leituras migradas sem mudar timing/custo/resultado: gate de pool e troca de stance, charge de medidor, blast/flash de carga do Zoner e aterrissagem. Condicao e leitura derivada de estado ja snapshotado, sem estado proprio no registro. Balanced e Zoner declaram o padrao sem sobrescrita local: comportamento identico, matriz seed 12345 com os mesmos confrontos (Balanced 35,0% [22,1%-50,5%] (14-26) sem mirrors; fingerprint muda porque hasheia os .tres de personagem). Nao abre as excecoes de cancel da etapa 2 nem muda balanceamento.
- Whiff-lag declarativo por golpe em 2026-12-25 (ideia do Rivals of Aether, pesquisa diaria; duracao dependente do resultado): cada .tres de golpe declara `whiff_recovery_multiplier` (padrao neutro 1.0 nos 64 golpes atuais, nenhum golpe real usa outro valor ainda — decisao golpe a golpe do autor). Sem contato (nem hit, nem block; trade conta contato), a recovery efetiva vira round(recovery x mult) em frames inteiros (.5 pra cima), resolvida com a variante close/far; com contato, recovery normal, inclusive contato tardio de projétil durante a recovery alongada. Startup/active nao mudam e cancel segue as regras atuais, sem abrir as excecoes da etapa 2. Vale pro ciclo corpo-a-corpo (AttackComponent) e pro de projétil (ProjectileAttackState); shoryuken/flash terminam pela fisica, sem relogio de recovery, entao o campo nao se aplica a eles, e golpe com recovery 0 nao alonga. `tools/validate_whiff_lag.gd` confere a faixa 1.0..2.0 nos 64 .tres (aviso se mult > 1.0 sem recovery), o painel F11 mostra a recovery no whiff e o multiplicador ao lado da normal, e resultado de contato + recovery efetiva entram no StateHash, com o estado do ciclo no snapshot/rollback pela reflexao existente. Comportamento identico: matriz seed 12345 com os mesmos confrontos (Balanced 35,0% [22,1%-50,5%] (14-26) sem mirrors; fingerprint muda porque hasheia os .tres de golpe, que ganharam o campo). Codigo/assets do Rivals sao proprietarios: ideia reimplementada, nada copiado.
- Orcamento de combo no defensor em 2026-12-26 (ideia do Skullgirls 2nd Encore, pesquisa diaria, na versao do autor SEM botao de burst — ele rejeitou a fuga ativa do IPS/Undizzy): cada .tres de golpe declara `combo_budget_cost` (padrao 0 nos 64 golpes atuais) e o CharacterData do defensor declara teto, frames de neutro antes de decair, decaimento por frame e fatores de dano/pushback (padrao neutro 1.0/1.0 nos dois personagens; nenhum valor real ativo ainda — decisao golpe a golpe do autor). O medidor do defensor enche ao levar hit em hitstun (corpo-a-corpo, projétil e grab; block e whiff nao acumulam) e so comeca a esvaziar apos os frames declarados livre em neutro; se um hit chegar com o medidor no teto ou acima (reset antes de esvaziar), o dano cai pelo fator declarado (round, minimo 1) e o pushback cresce pelo fator declarado — no canto, o afastamento extra que nao cabe antes da parede transfere pro atacante recuar durante o hitstun, com a mesma curva de decay do knockback. Sem botao, sem janela de burst, sem assist e sem abrir as excecoes de cancel da etapa 2. `tools/validate_combo_budget.gd` confere custo >= 0 nos 64 .tres e parametros/fatores dos personagens, o painel F11 mostra medidor/teto do defensor, custo do golpe e fatores efetivos, e medidor/contador de neutro/recuo entram no StateHash e no snapshot/rollback. Comportamento identico: matriz seed 12345 com os mesmos confrontos (Balanced 35,0% [22,1%-50,5%] (14-26) sem mirrors; fingerprint muda porque hasheia os .tres). Codigo/assets do Skullgirls sao proprietarios: ideia reimplementada, nada copiado.
- Cooldown declarativo por golpe e grupo em 2026-12-27 (ideia do Granblue Fantasy Versus: Rising, pesquisa diaria, substituto do shield do UNI2 que o autor nao quis usar por enquanto): cada .tres de golpe declara `cooldown_frames` (padrao neutro 0 nos 64 golpes atuais, nenhum valor real ativo ainda — decisao golpe a golpe do autor), `cooldown_group` (vazio = so o proprio golpe bloqueia; grupo nomeado = versoes do mesmo especial compartilham o bloqueio, com o cooldown do golpe usado, inclusive membro com frames 0) e `cooldown_start` (`uso` ao entrar no golpe, `contato` em hit/block/trade — whiff nao dispara, `fim_projetil` quando o projetil some por contato/clash/chao/fora da arena). Enquanto o gatilho nao chega o golpe/grupo fica pendente e tambem recusado; se o gatilho nunca vem (whiff, interrupcao antes do spawn) a pendencia limpa sem cooldown. Golpe/grupo em cooldown e recusado no gate de cancel e em transicao direta, sem gastar medidor nem carga (blast/flash de carga conferem antes de consumir a carga direcional) e sem entrar em estado de ataque; a IA passa pelo mesmo gate. Timer em frames inteiros decrementado no inicio do tick (hitstop pausa), reset de round zera, timers/pendencias entram no StateHash e no snapshot/rollback. `tools/validate_cooldown.gd` confere faixa 0..3600, grupo sem espacos e gatilho valido nos 64 .tres (aviso: fim_projetil sem projetil, grupo de um membro), e o painel F11 mostra frames/grupo/gatilho/restante/pendente. Sem shield/pushblock/guard cancel, sem burst e sem abrir as excecoes de cancel da etapa 2. Comportamento identico: matriz seed 12345 com os mesmos confrontos (Balanced 35,0% [22,1%-50,5%] (14-26) sem mirrors; fingerprint muda porque hasheia os .tres de golpe, que ganharam os campos). Codigo/assets do Granblue sao proprietarios: ideia reimplementada, nada copiado.
- Golpe condicional declarativo de uso limitado em 2026-12-28 (ideia do Mortal Kombat 11, Krushing Blow, pesquisa diaria, substituto da pressao de guarda do Guilty Gear -Strive- que o autor deixou para depois): cada .tres de golpe declara `conditional_trigger` (vazio = desligado, padrao nos 64 golpes atuais; `counter` = acertar o defensor atacando fora da recovery dele, `punish` = acertar o defensor na recovery do golpe dele, `whiffs_seguidos` = acertar depois de 3 whiffs seguidos do mesmo golpe, contato reseta a sequencia), `conditional_uses_per_match` (padrao 0, nenhum golpe real ativo ainda — decisao golpe a golpe do autor), `conditional_damage_multiplier` (1.0..3.0, aplicado apos scaling/triangulo/counter/orcamento, minimo 1) e `conditional_launch` (knockback pra cima, reacao juggle; em throw so o dano, launch nao se aplica a coreografia). Dispara sozinho no contato limpo com o gatilho cumprido, consumindo 1 uso da partida: persiste entre rounds, zera em partida nova; block, whiff e trade nao disparam nem consomem. Usos consumidos e sequencia de whiffs entram no StateHash e no snapshot/rollback. `tools/validate_conditional.gd` confere gatilho valido, usos 0..10 e multiplicador 1.0..3.0 nos 64 .tres (avisos: gatilho sem usos, usos sem gatilho, efeito morto/neutro), e o painel F11 mostra gatilho/usos restantes/efeito/whiffs. Sem pressao de guarda/shield/burst/assist e sem abrir as excecoes de cancel da etapa 2. Comportamento identico: matriz seed 12345 com os mesmos confrontos e duracoes (Balanced 35,0% [22,1%-50,5%] (14-26) sem mirrors; fingerprint 95d55e085f9282d8 -> 4140796d5924e5a9 porque hasheia os .tres de golpe, que ganharam os campos). Codigo/assets do Mortal Kombat 11 sao proprietarios: ideia reimplementada, nada copiado.
- Status temporario declarativo empilhavel em 2026-12-29 (ideia do Persona 4 Arena Ultimax, ailments, pesquisa diaria): cada .tres de golpe declara `status_id` (vazio = desligado, padrao nos 64 golpes atuais; `veneno`, `trava_movimento` ou `dreno_medidor`), `status_duration_frames` (padrao 0, nenhum golpe real aplica ainda — decisao golpe a golpe do autor) e `status_clear_on_hit` (o afetado se livra do status ao acertar limpo o oponente; block/trade nao limpam). O CharacterData do defensor declara a regra (`status_max_simultaneous` padrao 3: status diferentes coexistem ate o maximo, reaplicar o mesmo renova pela maior duracao entre restante e nova, aplicar um novo acima do maximo empurra o mais antigo pra fora) e os parametros dos efeitos (`status_effects`: veneno tira `tick_damage` a cada `tick_interval_frames` sem matar, para em 1 HP; trava_movimento multiplica a velocidade de caminhada/corrida por `speed_multiplier`; dreno_medidor transfere `amount` de medidor pro oponente a cada tick). Aplica so no contato limpo e no grab conectado (block e tech nao aplicam; trade aplica nos dois lados, sem limpar os clear_on_hit de ninguem). Timer em frames inteiros no inicio do tick (hitstop pausa), reset de round limpa, lista ordenada/timers entram no StateHash e no snapshot/rollback, e as condicoes nomeadas `tem_veneno`/`tem_trava_movimento`/`tem_dreno_medidor` leem o status ativo. `tools/validate_status.gd` confere id/duracao 0..3600 nos 64 .tres e regra/parametros dos personagens, e o painel F11 mostra o status do golpe e os ativos do defensor com o tempo restante. Sem shield/burst/assist/pressao de guarda e sem abrir as excecoes de cancel da etapa 2. Comportamento identico: matriz seed 12345 com os mesmos confrontos e duracoes (Balanced 35,0% [22,1%-50,5%] (14-26) sem mirrors; fingerprint muda porque hasheia os .tres, que ganharam os campos). Codigo/assets do Persona 4 Arena Ultimax sao proprietarios: ideia reimplementada, nada copiado.
- Janela de armadura declarativa por golpe em 2026-12-30 (ideia do Tekken 8, Power Crush, pesquisa diaria): cada .tres de golpe declara `armor_start_frame`/`armor_end_frame` (janela de frames do golpe, padrao 0..0 desligado nos 64 golpes atuais), `armor_max_hits` (padrao 0; nenhum golpe real usa ainda — decisao golpe a golpe do autor), `armor_damage_multiplier` (padrao 1.0), `armor_vs` (vazio = high,mid, o padrao do Power Crush; lista high/mid/low) e `armor_absorb_delay_frames` (padrao 0; congela o relogio do golpe apos absorver). Dentro da janela e do tipo declarado, o golpe absorve ate max_hits por execucao tomando o dano sem hitstun nem interrupcao, a transicao continua; baixo fora dos tipos e throw vencem, block nao consome, trade absorve dos dois lados, projetil conta pelo attack_level, KO vence sem consumir, e absorvido nao enche orcamento de combo, nao dispara golpe condicional nem stun/dizzy (status do contato limpo ainda aplica). Hits restantes/atraso entram no StateHash e no snapshot/rollback, `tools/validate_armor.gd` confere janela/faixas/tipos nos 64 .tres e o painel F11 mostra a declaracao do golpe e os hits restantes do defensor. Sem parry/shield/burst/assist/pressao de guarda/dash cancel/dano potencial/combo breaker e sem abrir as excecoes de cancel da etapa 2. Comportamento identico: matriz seed 12345 com os mesmos confrontos e duracoes (Balanced 35,0% [22,1%-50,5%] (14-26) sem mirrors; fingerprint muda porque hasheia os .tres, que ganharam os campos). Codigo/assets do Tekken 8 sao proprietarios: ideia reimplementada, nada copiado. No mesmo dia, o cancel de avanco pago do Street Fighter 6 e o dano potencial do Killer Instinct foram deixados para depois por decisao do autor (nao usados).
- Grafo de cancels + testador de combos existentes em 2026-12-31 (ideia do Framesmith adaptada a pedido do autor: testar vários combos com o grafo e diagnosticar quais pegam e quais não pegam por separação, proximidade ou passar por baixo no aéreo; nenhum gameplay, balanceamento ou exceção de cancel mudou, e nenhum combo novo foi criado): `tools/combo_graph.gd` gera o mapa das rotas por resultado a partir dos `.tres` (344 rotas por resultado e personagem, 198 executáveis por postura no hit; resto é rota teórica do tier, ex.: chão → aéreo sem jump-cancel) em `docs/grafo-de-cancels.md`/`.json`, e `tools/run_combo_tester.gd` executa as rotas executáveis de profundidade 2 dos dois personagens contra o outro, varreduras de distância/altura, Combo Trials e amostra em block, com diagnóstico elo a elo em `docs/testador-de-combos.md` (Equilibrado 157/198 combos de verdade a 150px, Zoner 172/198; quebras concentradas em aéreo passando por cima da hurtbox, cancel pra throw curto por poucos px e projétil aéreo sem ativação antes do pouso). Relatório determinístico (duas rodadas idênticas), matriz seed 12345 idêntica 35,0% (14–26).
- Testes combinados: 1349 checagens, 0 falhas, em 55 arquivos de teste (Fase B 18, Fase D 5, Fase E 17, comandos 8, hot-reload 7, gravação do dummy 8, núcleo da Fase F 31, wall jump/air dash 18, Combo Trials 19, frame data 42, frame data real 21, rebinding 34, harness de balanceamento 32, block de projétil da IA 14, avanço/pulo da IA 15, pressão da IA 21, blast do Zoner pacote 2 9, pacote 3 14, pacote 1 9, pacote 4 12, personalidade de CPU 11, trade simultâneo 10, offset simétrico 10, validador de pacote 12, mash do shoryuken 15, autoria de caixas 18, cancel por resultado 27, validador de cancel 17, determinismo 14, snapshot 36, física fixa 22, rollback 28, prompts dinâmicos 29, prioridade de transição declarada 21 e caixas/deslocamento 32 e caixas fase 2 12 e caixas fase 3 22 e caixas fase 5 19 e caixas Ryu deslocamento 58 e caixas Ryu fase 2 26 e caixas Ryu fase 3 89 e caixas Ryu fase 4 92 e caixas Ryu fase 5 16 e alinhamento visual 21 e cobertura da hurtbox 28 e barra S-Groove 18 e stance declarada 36 e condicoes nomeadas 30, whiff-lag 24, orcamento de combo 31, cooldown 37, golpe condicional 34, status temporario 38, armadura 33 e grafo de combos 29).
- Falta da Fase F: os outros 4 lutadores do blueprint e arte própria (hoje os dois usam sprites de referência). Online virou objetivo em 2026-12-21 e o determinismo fechou as etapas 0–5 (hash/replay, frame data real, snapshot, física própria em ponto fixo com espelho exato e rollback online UDP com predição/re-simulação/hash conferido; provado em loopback e com latência artificial, falta testar entre máquinas diferentes).


## Arquitetura

```text
Fighter (Node2D, exibicao; estado em ponto fixo)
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
|-- SimPhysics (fisica propria em ponto fixo: integracao simultanea,
|   pushbox simetrico, deteccao AABB/circulo das caixas)
|-- SimClock / StateHash / StateSnapshot (determinismo: relogio em
|   frames, hash de estado, snapshot/restauracao da luta)
|-- RollbackSession / RollbackSnapshot / OnlineMatch (online 1v1:
|   predicao + rollback + hash conferido, snapshot rapido do anel,
|   transporte UDP direto host/entrar por IP:porta)
|-- FightCamera2D
`-- FightHUD
```

Cada estado tem dimensões de **postura** (`stance_dim`), **força**
(`strength_dim`) e **tier de cancelamento** (`cancel_tier_dim`). O input gera
uma query, a FSM resolve o estado folha e o `CancelComponent` decide se a
transição é permitida.


## Testes

São 55 arquivos em `tests/`, 1.349 checagens no total. Rode um teste
isolado ou a suíte inteira (o `--fixed-fps 60` mantém o relógio da
simulação no ritmo real; sem ele, testes sensíveis a timing podem
falhar por velocidade, não por regressão):

```text
godot --headless --fixed-fps 60 --path . --script res://tests/test_fase_b.gd
for f in tests/test_*.gd; do godot --headless --fixed-fps 60 --path . --script "res://$f" || break; done
```

Validadores estáticos (ferramentas, não são testes):

```text
godot --headless --path . --script res://tools/validate_fighters.gd
godot --headless --path . --script res://tools/validate_fighters.gd -- --strict-publication
godot --headless --path . --script res://tools/validate_cancel.gd
godot --headless --path . --script res://tools/validate_priority.gd
godot --headless --path . --script res://tools/validate_stances.gd
godot --headless --path . --script res://tools/validate_conditions.gd
godot --headless --path . --script res://tools/validate_whiff_lag.gd
godot --headless --path . --script res://tools/validate_combo_budget.gd
godot --headless --path . --script res://tools/validate_cooldown.gd
godot --headless --path . --script res://tools/validate_conditional.gd
godot --headless --path . --script res://tools/validate_status.gd
godot --headless --path . --script res://tools/validate_armor.gd
```

Grafo de cancels e testador de combos (ferramentas, não são testes):

```text
godot --headless --path . --script res://tools/combo_graph.gd -- --out=docs/grafo-de-cancels.md --json=docs/grafo-de-cancels.json
godot --headless --fixed-fps 600 --path . --script res://tools/run_combo_tester.gd -- --out=docs/testador-de-combos.md
```

Harness de balanceamento e fuzz (ferramenta, não é teste):

```text
godot --headless --fixed-fps 60 --path . --script res://tools/run_balance.gd -- --mode=sim --matches=4 --rounds=2 --level=2 --seed=12345
godot --headless --fixed-fps 60 --path . --script res://tools/run_balance.gd -- --mode=matrix --matches=20 --rounds=2 --level=2 --seed=12345
godot --headless --fixed-fps 60 --path . --script res://tools/run_balance.gd -- --mode=fuzz --frames=36000 --seed=12345
```

Detalhes de cada teste em [`tests/README.md`](tests/README.md).

Ressalvas: vários sistemas foram validados por teste headless, não em
partida longa nem jogando — sensação no canto, timing da IA, legibilidade
do painel F11 e do rebinding ainda precisam de confirmação em jogo.

## Projetos pesquisados e o que entrou

Pesquisa diária de projetos de jogos de luta comparados com este jogo; só entra o que for aprovado.

- **OmdLab** (https://github.com/omd24/OmdLab) — entrou: hot-reload dos `.tres` de move data no treino. Não usado: editor de animação frame a frame.
- **OpenKumite** (https://github.com/openkumite/openkumite) — entrou: gravação/reprodução de inputs do dummy no treino (F5/F6). Não usado: o rollback/replay dele; o rollback deste jogo veio do determinismo (etapa 5).
- **Ultimate MUGEN** (https://github.com/juninmd/ultimate-mugen) — entrou: Combo Trials no treino (F9/F10). Não usado: modos Arcade/Survival/Tag/Story, marketplace e importação de personagens M.U.G.E.N.
- **Dangal** (https://forum.snapcraft.io/t/dangal-1-0-a-free-native-2d-fighting-game-for-linux/54877) — proposto, aguardando decisão: props destrutíveis/reativos no cenário. Não usado: roster de 10 lutadores, Arcade com história e boss, continues, ultra com cut-in e distribuição.
- **Black Trigram** (https://github.com/Hack23/blacktrigram) — entrou: dimensao de stance de combate declarada em dados (pool de golpes por stance, troca so em neutro declarado, validador, snapshot/hash). Não usado: simulador 3D, pontos vitais e arquétipos dele.
- **Fray** (https://github.com/Pyxus/fray) — entrou: registro de condicoes nomeadas com escopo global/local por stance, pre-requisito separado de avanco, inversao/referencia ao global e validador. Não usado: framework inteiro, estados compostos e inputs compostos dele.
- **Rivals of Aether** (https://rivalsofaether.com/press/) — entrou: whiff-lag declarativo por golpe (`whiff_recovery_multiplier` no .tres, padrao neutro 1.0, validador de faixa, leitura no F11). Não usado: platform fighter/ring-out, roster/cenarios/assets/codigo proprietarios, janela de charge e flags can_* dele.
- **Skullgirls 2nd Encore** (https://store.steampowered.com/app/245170/) — entrou na versao do autor, sem burst: orcamento de combo no defensor declarado em dados (`combo_budget_cost` no .tres, teto/decaimento/fatores no CharacterData, validador de faixa, leitura no F11), com dano reduzido e afastamento maior no reset e recuo do atacante no canto. Não usado: botao/janela de burst do IPS/Undizzy (rejeitado pelo autor), assists/time, chain system, roster/cenarios/assets/codigo proprietarios.
- **Granblue Fantasy Versus: Rising** (https://rising.granbluefantasy.jp/en) — entrou: cooldown declarativo por golpe e grupo (`cooldown_frames`/`cooldown_group`/`cooldown_start` no .tres, padrao neutro 0, gatilhos uso/contato/fim_projetil, validador de faixa, leitura no F11). Não usado: Bravery Points/Brave Counter/Raging Strike, inputs simplificados como pacote, Skybound Arts, roster/cenarios/assets/codigo proprietarios. O shield defensivo do UNDER NIGHT IN-BIRTH II Sys:Celes, proposto no mesmo dia, nao foi usado por enquanto por decisao do autor.
- **Mortal Kombat 11** (https://warnerbrosgames.com/article/official-mortal-kombat-11-launch-announcement) — entrou: golpe condicional declarativo de uso limitado (`conditional_trigger`/`conditional_uses_per_match`/`conditional_damage_multiplier`/`conditional_launch` no .tres, padrao desligado, gatilhos counter/punish/whiffs_seguidos, usos por partida, validador de faixa, leitura no F11). Não usado: Fatal Blow, variacoes customizadas, Fatalities, roster/cenarios/assets/codigo proprietarios. A pressao de guarda do Guilty Gear -Strive-, proposta no mesmo dia, foi deixada para depois por decisao do autor (nao usado).
- **Persona 4 Arena Ultimax** (https://store.steampowered.com/app/1602010/Persona_4_Arena_Ultimax/?curator_clanid=33635445) — entrou: status temporario declarativo empilhavel (`status_id`/`status_duration_frames`/`status_clear_on_hit` no .tres, padrao desligado, regra/parametros no CharacterData, efeitos veneno/trava_movimento/dreno_medidor, validador, leitura no F11). Não usado: Persona cards/burst/One More Cancel como pacote, panic invertendo inputs como efeito obrigatorio, roster/cenarios/assets/codigo proprietarios.
- **Tekken 8** (https://tekken.com/) — entrou: janela de armadura declarativa por golpe inspirada no Power Crush (`armor_start_frame`/`armor_end_frame`/`armor_max_hits`/`armor_damage_multiplier`/`armor_vs`/`armor_absorb_delay_frames` no .tres, padrao desligado, validador, leitura no F11). Não usado: Heat System, Rage Art, sidestep/movimento 3D, Ghost Battle, Arcade Quest, lobby, roster/cenarios/assets/codigo proprietarios. No mesmo dia, o cancel de avanco pago do Street Fighter 6 (https://www.streetfighter.com/6/mode/fightingground) foi deixado para depois ate o autor definir a mecanica de correr/dash, e o dano potencial do Killer Instinct: Anniversary Edition (https://www.xbox.com/en-ie/games/store/Killer-Instinct-Anniversary-Edition/9N2HB4MWG7HM) tambem foi deixado para depois (nao usados).
- **Framesmith** (https://github.com/RobDavenport/framesmith) — entrou adaptado: grafo de cancels gerado dos `.tres` (`tools/combo_graph.gd`, mapa em `docs/grafo-de-cancels.md`/`.json`) e testador de combos existentes sobre o grafo (`tools/run_combo_tester.gd`, diagnóstico elo a elo em `docs/testador-de-combos.md`), sem criar combo novo. Não usado: ferramenta/editor, formato JSON de autoria, exportadores e MCP dele (sem licença na raiz; ideia reimplementada).
- **FightingChampion** (projeto anterior do autor, resgatado do Replit) — entrou: blueprint da Fase F, com Zoner de charge, mistura de arquétipos e triângulo de vantagem, menu/seleção de personagem, IA em níveis de dificuldade, wall cling/wall jump e air dash. Não usado ainda: os outros 4 lutadores do blueprint e arte própria.
- **SF3comp** (https://github.com/tmcleroy/sf3comp) — entrou: frame meter e painel de frame data no treino (F11). Não usado: dummy com bloqueio aleatório/após o 1º golpe e drill de hit-confirm, rewind/practice point, rollback online, replay com takeover e modos tag/ring out/survival.
- **DareFightingICE** (https://www.ice.ci.ritsumei.ac.jp/~ftgaic/index-2.html) — na lista, não usado ainda (decisão de 2026-12-15): cues de áudio acessíveis propostos e adiados. Não usado: plataforma de IA de pesquisa.
- **Iron Verdict** (https://github.com/CptNope/Iron-Verdict) — entrou: harness de balanceamento por simulação IA x IA + fuzz de inputs (`tools/run_balance.gd`). Não usado: Story/Arcade/Survival/Team Battle, tutorial interativo, botão de especial com um botão, replays por código e online lockstep.
- **RenYing** (https://github.com/BigBrainDevBros/RenYing) — não utilizado (decisão de 2026-12-17): modo Caos com mutações periódicas proposto e recusado. Não usado: online rollback, roster de 21 heróis, modos em equipe, Ink Ball, Terrain Clash e histórias.
- **3D Fighter** (https://github.com/clintcan/3d-fighter) — entrou: personalidade de CPU por personagem nos dados (`CharacterData`/`.tres`). Não usado: 3D com sidestep, online com lobby e espectadores, Arcade em escada, replays com seek, roster e cenários próprios.
- **STICKBLADE ARENA** (https://github.com/Cometbuster4969/STICKBLADE-ARENA) — entrou: intervalo de confiança de Wilson 95% e fingerprint da medição no relatório do harness. Não usado: benchmark de LLMs, votação cega, Elo por célula, armas/física Pymunk e frontend web.
- **Super Bash Folds** (https://github.com/Swarek/Super_Bash_Folds.git) — entrou: validador de pacote de lutador com manifesto e proveniência/licença por asset (`tools/validate_fighters.gd`). Não usado: engine TypeScript/Three.js, pacotes de cenário e o restante do jogo.
- **TOKKEN** (https://github.com/lexdoudkin/tokken) — entrou: matriz completa automática no harness (`--mode=matrix`, roster descoberto dos `.tres`, todos contra todos dos dois lados com tabela sinalizando fora da faixa 45–55%). Não usado: paródia/roster de modelos de IA, online rollback, leaderboard, comentários ao vivo, PWA/touch.
- **Fxll3n/FightEngine** (https://github.com/Fxll3n/FightEngine) — entrou: autoria visual de hitbox/hurtbox por frame no treino (B congela e mostra as caixas sobre o sprite; ajuste com teclas gravando offset/tamanho no `.tres` só no Enter). Não usado: plugin inteiro, LimboAI e os nós HitBox2D/HurtBox2D dele.
- **DARKLINGS** (https://github.com/kidagine/Darklings-FightingGame) — entrou: determinismo etapas 0+1 (hash de estado por frame com replay provado dos dois lados; projétil no tick de física, relógio por contador de frames, transições de round em frames, RNG cosmético isolado), etapa 2 (frame data real nos `.tres`, animação só exibe), etapa 3 (snapshot/restauração do estado completo), etapa 4 (física própria em ponto fixo, integração simultânea e detecção AABB/círculo próprias, espelho exato) e etapa 5 (rollback online UDP: input delay, predição, anel de snapshots rápidos, re-simulação e hash conferido com desync reportado; provado em loopback/latência artificial). Entrou também: prompts dinâmicos por dispositivo lendo o rebinding F12 (banner de seleção, rodapé do HUD, painel F2, checklist de trials e painel F12, com fallback prefixado quando o binding é do outro dispositivo). Não usado: Unity, lobby/replay online, diálogo/vídeos, skins, produto free-to-play. Licença educacional sem uso comercial sem permissão: ideia reimplementada, nada copiado.

- **SunForce** (https://github.com/lomefin/sunforce) — entrou: prioridade de transição declarada em dados (`data/priority/transition_priority.tres`: ordem de avaliação dos moves e desempate do roteador dimensional, com `tools/validate_priority.gd` acusando nome faltando/duplicado/desconhecido). Não usado: código/assets dele (sem licença), TypeScript/WebGL2, roster/golpes dele.

### Pesquisa inicial (08/12/2026)

Projetos pesquisados na varredura inicial, antes da pesquisa diária. Foram estudados como referência; do Castagne entraram o rebinding de controles (F12) e o cancel por resultado (etapa 1), os demais não foram incorporados.

- **Castagne** — engine de luta para Godot (linha estável Godot 3; reescrita em Rust/Godot 4 em andamento), com editor de personagem e rollback. Entrou: rebinding de controles do P1 (F12 na seleção) e cancel por resultado com lista de golpes já usados (etapa 1, reproduzindo as regras anteriores). Não usado: o resto (engine/editor/rollback).
- **Sakuga Engine** — framework de luta Godot 4 em C#, com rollback e movesets como Resources. Não usado.
- **Godot Rollback Netcode** — addon de rollback/predição estilo GGPO para Godot 4. Não usado.
- **netfox** — biblioteca de netcode para Godot 4, com rollback cliente-servidor. Não usado.
- **SG Physics 2D** — física 2D determinística em fixed-point para Godot, pensada para rollback. Não usado.
- **UFE 2** (Universal Fighting Engine 2) — engine de luta paga para Unity, com editores visuais de personagem/golpe. Não usado.
- **FOOTSIES** — jogo de luta minimalista de 1 botão, com online GGPO. Não usado.
- **SLOPArena** — platform fighter 3D com simulação determinística e rollback. Não usado.
- **Night Sky Engine** — framework de luta 2D/2.5D para Unreal Engine, com rollback via GGPO. Não usado.
- **thousand_fighters** — projeto em Phaser 3/TypeScript, com golpes como dados e frame data por lutador. Não usado.
- **StreetPhyter** — protótipo em Phaser, abandonado pelo autor. Não usado.
- **brawler_tut** — tutorial de jogo de luta 2D (Coding With Russ). Não usado.
- **OpenBOR** — engine C de beat 'em up side-scrolling, com scripting e módulos. Não usado.
- **Paintown** — jogo/engine C++ de beat 'em up com modo versus e implementação de MUGEN embutida. Não usado.
- **GGPO/GGRS** — SDKs de rollback online (GGPO original e reimplementação em Rust). Não usado.
- **rugen** — reimplementação de MUGEN/Ikemen em Rust, com simulação determinística e rollback. Não usado.
- **MUGEN/Ikemen GO** — engine clássica de luta orientada a dados de personagem (estados, comandos, caixas) e sua reimplementação aberta. Não usado.
- **Fighter Factory/Char Factory** — editores de personagem MUGEN/Ikemen GO, com editor de hitboxes e medição de frame data. Não usado.

## Plano de desenvolvimento

O plano a partir desta versão está em
[`docs/plano-a-partir-da-versao-2.md`](docs/plano-a-partir-da-versao-2.md):
congelar e medir a base, testes de regressão, limpeza sem mudar gameplay,
dados de golpe centralizados em Resources, completar throw/guard/stun/IA/
treino, conteúdo e menus (Fase F em andamento: núcleo do blueprint pronto,
faltam os outros 4 lutadores e arte própria) e online com rollback
(etapa 5 do determinismo, dentro e medida; falta testar entre
máquinas diferentes).

## Pendências conhecidas

- Sprites de referência não devem ir para uma versão comercial; trocar por
  arte própria ou licenciada antes de publicar. Ver
  [`docs/assets-e-licenca.md`](docs/assets-e-licenca.md).
- Online entre máquinas diferentes ainda não foi testado: o rollback
  está provado em loopback UDP e com latência artificial entre pares
  lógicos, mas rede real (NAT/port forwarding, jitter de internet,
  sensação com input delay) precisa de confirmação jogando em duas
  máquinas. Sem lobby/matchmaking/espectadores/criptografia por ora.
- Ao fechar, a Godot avisa "resources still in use at exit" (scripts com
  referências tipadas cíclicas entre classes). Confirmado na cena principal;
  é só aviso de saída, sem efeito no gameplay. Remover as anotações de tipo
  reduziria o aviso, mas perderia segurança de tipos — não vale a troca.
