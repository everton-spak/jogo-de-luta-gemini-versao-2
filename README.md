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
- Validador de pacote de lutador em 2026-12-19 (ideia do Super Bash Folds, nenhum número de balanceamento mudou): cada lutador tem manifesto JSON em `data/characters/manifests/` declarando os assets que usa, com proveniência e licença por asset (arquivo ou pasta) e marca de referência temporária. `tools/validate_fighters.gd` confere manifesto de todo o roster, asset declarado existente, asset de mídia usado declarado, proveniência/licença preenchidas, sprite compartilhado entre lutadores e bloqueio de publicação/venda para referência temporária ou licença desconhecida (`--strict-publication` sai com código 2 se houver bloqueio). No estado atual ele passa sem erros, mas aponta 269 sprites compartilhados entre Equilibrado e Zoner (o Zoner ainda é o mesmo sprite tingido de verde) e bloqueios de publicação dos dois, porque os sprites de referência têm licença desconhecida — pacote válido para desenvolvimento, não publicável/vendável até entrar arte própria ou licenciada. Como adicionar lutador novo ao manifesto: `data/characters/manifests/README.md`.
- Intervalo de confiança e fingerprint no harness em 2026-12-18 (ideia do STICKBLADE ARENA, nenhum número de balanceamento mudou): o relatório do `tools/run_balance.gd` mostra cada win rate com intervalo de Wilson 95% (ex.: 55,0% [44,1%-65,4%] (44-36)) e um fingerprint da medição, hash dos parâmetros da rodada, dos `.tres` de golpes/personagens (vida, counter, personalidade), do peso do triângulo, da regra de chip e do nível de IA — medições com fingerprint diferente não devem ser somadas, porque são versões diferentes do balanceamento.
- Reaperto com brilho no shoryuken em 2026-12-19 (decisão do autor, nenhum número de balanceamento mudou): apertar de novo o mesmo botão de soco durante o golpe rearma só o brilho visual da carga, sem congelar o personagem, sem afundar/agachar o sprite, sem matar a subida no ar e sem mudar dano (LP 105, HP 140). Antes, o reaperto reativava a fase de carga: mash no chão derrubava a subida de 195px pra 42px (LP) e de 293px pra 35px (HP), e no ar zerava a velocidade vertical e caía pra FallState. A carga de verdade continua igual: segurar na fase inicial carrega (forte 1,5x com 1,2s, super 2,5x com 3s) e soltar lança; depois do release, reaperto é só visual, também nos outros golpes de carga (hadouken, tatsumaki, joudan), sem travar nenhum deles.
- Matriz completa automática no harness em 2026-12-19 (ideia do TOKKEN, nenhum número de balanceamento mudou): `--mode=matrix` descobre o roster automaticamente dos `.tres` em `data/characters/` (lutador novo entra só com o arquivo de dados, sem mudar código), roda todos contra todos dos dois lados incluindo mirrors — com os 6 lutadores do blueprint serão 36 confrontos direcionados — e entrega tabela-resumo por confronto com placar, win rate com intervalo de Wilson 95%, duração média do round, fingerprint da medição e sinalização dos confrontos fora da faixa de equilíbrio combinada de 45–55% (mirrors sinalizados à parte, como checagem de assimetria de lado). O modo `--mode=sim` continua igual.
- Autoria visual de hitbox/hurtbox por frame em 2026-12-20 (ideia do Fxll3n/FightEngine, nenhum número atual mudou): no treino, **B** congela o jogo e mostra a hitbox (vermelha) e a hurtbox (verde) sobre o sprite do P1, com golpe, variante close/far, animação e frame identificados. `[`/`]` troca o golpe, Tab alterna close/far, `,`/`.` avança e volta frame, setas movem a hitbox (Ctrl = passo de 5px), Shift+setas muda o tamanho, R desfaz o rascunho, Enter grava offset/tamanho de volta no `.tres` do golpe e Esc/B cancela sem gravar nada. Abrir, ajustar e cancelar não altera arquivo nenhum. Limite honesto: a hurtbox atual é por postura (stand/crouch/air), não por frame de golpe, então ela é mostrada mas não editada nem gravada; active/recovery/total mostrados são os do frame data real dos `.tres` (etapa 2 do determinismo), por variante close/far. Pra criar os 4 lutadores restantes: duplicar um `.tres` de golpe parecido, apontar o estado pra ele e ajustar a caixa vendo o sprite, em vez de chutar número.
- Cancel por resultado, etapa 1, em 2026-12-20 (ideia do Castagne, nenhum número de balanceamento mudou): o `CancelComponent` agora decide também pelo resultado do contato, com listas separadas whiff/block/hit/neutral dizendo quais categorias de regra valem em cada resultado, e registra os golpes já usados na sequência, bloqueando repetir um deles fora do self-cancel permitido (anti-loop sem depender só do limite de special-cancels). As listas padrão reproduzem exatamente as regras anteriores (tier, janela de fase, gatling, self-cancel, hit-confirm e limite de special-cancels): matriz seed 12345 antes e depois idêntica, Balanced 57,5% (23–17) sem mirrors, mesmo fingerprint. Exceções por golpe (cancela no hit mas não no block, cancel no whiff) são etapa 2, uma de cada vez e só com aprovação.
- Validador estático dos dados de cancel em 2026-12-20 (ideia da comparação de FSMs, NSGo framedata e Klotho, nenhum comportamento mudou): `tools/validate_cancel.gd`, no padrão do validador de pacote, só lê dado e confere listas whiff/block/hit/neutral, categorias, janela de fase, tiers e frames dos 33 golpes folha, destinos de cancel declarados (etapa 2: destino inexistente, janela fora do golpe e cancel impossível pelo tier viram erro), loops que o anti-loop não cobre e `move_data_overrides` de cada personagem. No estado atual passa sem erros, com 2 avisos reais de rapid fire (self-cancel do LP em pé e agachado, loop intencional fora do anti-loop) e nota de limite: sem destinos declarados por golpe (derivados das regras). Desde a etapa 2 do determinismo ele também exige frame data real em todo golpe folha (active+recovery zerado ou variante close sem frames próprios vira erro, inclusive nos overrides de personagem). Rode ao criar lutador novo ou exceção da etapa 2, antes de jogar.
- Determinismo etapas 0+1 em 2026-12-21 (ideia do DARKLINGS, nenhum número de balanceamento mudou): hash de estado por frame (`components/game/StateHash.gd` — posição, velocidade, HP, barras, facing, estado da FSM, projéteis; cosmético fora) com replay provado em teste: partida IA x IA gravada pelos inputs (8.939 frames) re-simulada duas vezes com hash idêntico frame a frame, e o mesmo com os lados trocados (6.506 frames). Vazamentos de tick fechados: projétil anda no tick de física (não no delta variável do render), `SimClock` deriva do contador de frames de física também no jogo normal (sem relógio de parede; durações das janelas de input preservadas), transições de round/intro do MatchManager contadas em frames (sem `create_timer`; o slow-mo do K.O. via `Engine.time_scale` saiu, porque escalava o delta da física — a pausa do K.O. continua, em frames), timer do round e regen/hot-reload/trials do treino no tick de física, e RNG cosmético (shake de câmera, spark de VFX) com gerador próprio isolado do global. Achado honesto: espelhar a partida frame a frame não fecha — a ordem de processamento (Player1 antes de Opponent no `move_and_slide` + pushbox) quebra a simetria em ~0,5px no primeiro contato encostado; isso é território da etapa 4 (física própria). Na matriz seed 12345 o placar andou de Balanced 57,5% (23–17) pra 55,0% (22–18) sem mirrors, mesmo fingerprint; diagnóstico A/B no mirror do Zoner (11–9 antes, 6–14 depois, 12–8 revertendo só o projétil pro render) mostra que a causa é o projétil no tick de física conectando um frame antes — timing correto de simulação, sem compensação em número de balanceamento, e o placar novo cai dentro da faixa combinada de 45–55%. Etapas seguintes: frame data real nos `.tres` (2, concluída no item abaixo) e snapshot/restauração (3).
- Determinismo etapa 2 em 2026-12-21 (ideia do DARKLINGS, nenhum número de balanceamento mudou): frame data real nos `.tres` — `active_frames`/`recovery_frames` de todo golpe folha medidos da animação quando ela era o relógio (startup 3; corpo a corpo com hitbox ativa até o último frame, recovery 0; variante close/far com frames próprios; projétil com `spawn_tick` 31 e o antigo `recovery_time` em segundos convertido pros frames que o timer realmente consumia: 0,25s/0,26s = 16f, 0,35s/0,36s = 22f). A animação virou só exibição: spawn, fim de golpe, pausa de carga (`charge_pause_tick`) e freeze de viagem do joudan (`travel_pause_clock`) são contagem de frames, e o relógio do golpe reproduz os ticks em que a animação avançaria — inclusive segurar o botão antes da pausa engajar (atrasa o launch, não o fim), o tick extra que o sprite ganhava no fim do hitstop com a FSM ainda congelada e o reinício da animação quando o hitstop começava no tick em que ela já tinha acabado (o golpe durava outra animação inteira, hitbox ativa incluída). Exceções documentadas no `MoveData`: shoryuken/flash encerram pela física (descida/pouso), com total nominal medido no `.tres` pro painel/validador; o relógio do joudan (53f) exclui o freeze de viagem, cuja duração de parede varia com distância/parede; `.tres` de FSM pai seguem zerados por não serem golpes. Equivalência provada: medição de todos os golpes (close/far/ar/carga) idêntica antes/depois, partida IA x IA seed 12345 com snapshot/hash idêntico frame a frame nos 8.939 frames, matriz seed 12345 com o mesmo placar da baseline (Balanced 55,0% (22–18) sem mirrors; fingerprint novo, porque ele hasheia o conteúdo dos `.tres`), replay/hash do teste de determinismo intactos e fuzz de 36.000 frames sem violação. Etapa 3 (snapshot/restauração) concluída no item abaixo, uma de cada vez e medida.
- Determinismo etapa 3 em 2026-12-21 (ideia do DARKLINGS, nenhum número de balanceamento mudou): snapshot e restauração do estado completo da luta (`components/game/StateSnapshot.gd`) — `capture(MatchManager)` devolve um Dictionary serializável (tipos simples, ~580 KB via `var_to_bytes` na partida de teste) e `restore(MatchManager, snapshot)` volta a luta praquele frame, quantas vezes for, sem mutar o snapshot. Entra tudo que define a simulação: lutadores (posição/velocidade/on_floor, HP, barras meter/guard/stun, facing, postura/geometria dos colliders, FSM ativa e contadores de todos os estados, relógio/charge do golpe, hitbox ativa e quem já acertou, invuln, hitstop, combo scaling, cancel usados/resultado, buffer/histórico/charge de input, sprite com animação/frame/tocando-ou-pausado), projéteis vivos recriados da cena (posição/dono/dano/hitstun/knockback), MatchManager (fase/round/vitórias/timer, treino, dummy, trials), fila de contatos do StrikeResolver, `SimClock` (virtual ou offset no jogo normal) e IA interna/externa com estado do RNG. Pra isso as sequências temporizadas do MatchManager (intro 42f, pausa do K.O. 36+96f, revive do treino 72f) deixaram de ser corrotinas com `await` — cujo estado não dá pra fotografar — e viraram contadores explícitos tickados no sinal `physics_frame` (o ponto em que a corrotina retomava), reproduzindo o timing antigo (partida seed 12345: mesmos 8.939 frames, vencedor e HP; matriz seed 12345 idêntica à baseline, Balanced 55,0% (22–18) sem mirrors e mirror do Zoner 6–14; só o hash lido no tick em que o novo round começa já mostra a intro, 2 registros por partida de 3 rounds). Pares de Area2D já sobrepostos no snapshot não geram `area_entered` duplicado na restauração (supressão curta por par no StrikeResolver). Fora do snapshot, só cosmético: câmera/shake, HUD/banner, ghosts/sparks e tweens de flash (mortos na restauração). Prova em `tests/test_snapshot.gd`: IA x IA seed 12345, snapshot no frame 300, continua até 600; restaura e re-simula com a IA viva até 600 com hash idêntico frame a frame, duas vezes do mesmo snapshot (segunda de cópia serializada), mais cenários forçados de projétil vivo em recovery, hitstop, pausa de carga, intro e revive. É a base de rewind de treino e de rollback (Fase G, adiada): rewind no treino fica proposto, sem tecla inventada — falta decidir o comando e o custo de guardar snapshots em anel (~580 KB cada pede delta/poda antes de virar recurso de todo frame).
- Determinismo etapa 4 em 2026-12-21 (ideia do DARKLINGS, online virou meta e nenhum número de balanceamento mudou): física própria em ponto fixo (`components/game/SimPhysics.gd`, 1px = 1024 subpixels) substituindo o núcleo de física da engine — sem corpo físico, slide, áreas ou shapes decidindo gameplay. Posição/velocidade autoritativas dos lutadores e projéteis em inteiro (`Fighter.sim_pos/sim_vel`, projétil idem; o nó `Node2D` é só exibição), integração manual a 60 Hz com resto acumulado por eixo (divisão truncada pra zero, função ímpar: espelhar nega o passo exato), os dois lutadores integrados ao mesmo tempo depois de decidirem, pushbox simétrico uma vez por tick (metade/metade, canto transfere o resto, quem cai na cabeça do outro escorrega sozinho), chão/paredes como planos da arena com a AABB do corpo por postura (repouso na geometria exata; a engine parava ~0,07px antes pelo safe margin) e detecção própria de caixas: hitbox/hurtbox/throw/proximity como AABB inteiras (borda encostada não conta), projétil com o círculo dele em teste círculo-AABB inteiro e clash círculo-círculo, entered/exited por diff do conjunto de pares entre ticks. O atraso de 1 tick que ligar/desligar a shape tinha na engine foi reproduzido (estado de detecção das caixas capturado no início do tick): sem isso o golpe corpo a corpo conectava 1 frame antes e a matriz andava pra Balanced 67,5% (27–13); com o timing preservado (A/B: LP a 140px acerta no frame 4 antes e depois, projétil a 500px no 60, walk no canto e ápice do pulo iguais), a matriz seed 12345 ficou Balanced 57,5% (23–17) sem mirrors contra 55,0% (22–18) da baseline — uma partida em 40, intervalo de Wilson [42,2%–71,5%] incluindo a baseline, sem compensação em balanceamento; o resíduo vem da integração simultânea/pushbox simétrico/facing pós-integração, que são o ponto da etapa. Espelho fechou: partida mirror gravada pelos inputs (2.758 frames) re-simulada com inputs espelhados e lados trocados com hash espelhado idêntico frame a frame e vitórias trocadas (2–0 → 0–2), fechando a assimetria de ~0,5px da etapa 0+1. Replay/hash e snapshot/restauração continuam provados (snapshot versão 2, overlaps e estados de detecção do SimPhysics no lugar dos pares de área; ~560 KB na prova central; dois bugs pré-existentes do restore expostos pelo cenário novo foram corrigidos: array tipado do histórico de inputs não restaurava e curva restaurada sem bake/com clamp achatava o arranque do dash). Limites honestos: constantes autoradas continuam float nos `.tres`/cena e são quantizadas na borda, o multiplicador da curva de pulo ainda é amostrado em float antes de quantizar o incremento, barras/timer seguem float e animação/câmera/VFX são cosméticos fora do núcleo. Etapa 5 (rollback online) é a seguinte, sobre esta base: falta transporte/predição/re-simulação com inputs remotos e o custo do snapshot pede delta/poda pro anel.
- Testes combinados: 546 checagens, 0 falhas, em 31 arquivos de teste (Fase B 18, Fase D 5, Fase E 17, comandos 8, hot-reload 7, gravação do dummy 8, núcleo da Fase F 31, wall jump/air dash 18, Combo Trials 19, frame data 42, frame data real 21, rebinding 34, harness de balanceamento 32, block de projétil da IA 14, avanço/pulo da IA 15, pressão da IA 21, blast do Zoner pacote 2 9, pacote 3 14, pacote 1 9, pacote 4 12, personalidade de CPU 11, trade simultâneo 10, offset simétrico 10, validador de pacote 12, mash do shoryuken 15, autoria de caixas 18, cancel por resultado 27, validador de cancel 17, determinismo 14, snapshot 36 e física fixa 22).
- Falta da Fase F: os outros 4 lutadores do blueprint e arte própria (hoje o Zoner usa o mesmo sprite do Equilibrado, com cor verde). Online virou objetivo em 2026-12-21: determinismo etapas 0–4 dentro (hash/replay, frame data real, snapshot, física própria em ponto fixo com espelho exato); falta a etapa 5 (rollback online: transporte, predição e re-simulação com inputs remotos).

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
- Cancelamentos por tier, janela de fase, gatling, self-cancel, hit confirm, listas por resultado de contato (whiff/block/hit/neutral) e anti-loop de golpes já usados na sequência.
- Input com histórico, motions, charge e prioridade explícita
  (shoryuken antes de hadouken).
- Bloqueio, knockdown, wakeup, throw tech, dizzy, guard broken e wall splat.
- Hitstop, scaling de combo, stun, guard meter e medidor de especial.
- Modo treino: F1 liga/desliga, F2 alterna o dummy (desligado/parado/bloqueando), F3 reseta as posições, F5 grava inputs controlando o oponente, F6 reproduz a gravação em loop, F9 liga os Combo Trials (checklist de sequências por personagem, 3 por lutador), F10 pula pro próximo trial e F11 liga o frame meter/painel de frame data (startup/active/recovery, hitstun/blockstun e vantagem on hit/on block medida) e B abre a autoria visual de hitbox/hurtbox por frame (congela, `[`/`]` golpe, Tab close/far, `,`/`.` frame, setas movem, Shift+setas tamanho, Enter grava no `.tres`, Esc/B cancela); reinício com R. Com o treino ligado, salvar um `.tres` em `data/moves/` recarrega os números do golpe na hora (hot-reload), pra balancear sem fechar o jogo.
- IA do oponente: F4 liga/desliga; aproxima de longe e às vezes usa hadouken, pune de perto e bloqueia ataques. F7 alterna a dificuldade (Fácil/Normal/Difícil).
- Dois personagens jogáveis: Equilibrado (236/623) e Zoner de charge (trás→frente+soco, baixo→cima+chute), com mistura de arquétipos e triângulo de vantagem nos dados. Menu e seleção: tela de título, A/D escolhem o personagem, Enter luta, F8 volta pra seleção.
- Mobilidade aérea: air dash com LP+LK no ar (uma vez por pulo), wall cling e wall jump pra sair do canto.
- Throw normal de perto com LK+HP (e tech com o mesmo comando); super throw também agarra.
- Comandos compostos: LP+LK dash, LK+HP throw/tech, LP+HK dodge, HK+HP charge de medidor segurando.
- Controles do P1 remapeáveis: F12 na seleção (setas navegam, Enter captura a nova tecla/botão de gamepad, R volta ao padrão, Esc fecha); salvo em `user://key_bindings.cfg`.

## Como rodar

1. Abra o projeto na Godot 4.6 importando o `project.godot`.
2. Rode a cena principal com F5.

## Testes

```text
godot --headless --path . --script res://tests/test_fase_b.gd
godot --headless --path . --script res://tests/test_fase_d.gd
godot --headless --path . --script res://tests/test_fase_e.gd
godot --headless --path . --script res://tests/test_comandos.gd
godot --headless --path . --script res://tests/test_hot_reload.gd
godot --headless --path . --script res://tests/test_dummy_record.gd
godot --headless --path . --script res://tests/test_fase_f.gd
godot --headless --path . --script res://tests/test_wall_airdash.gd
godot --headless --path . --script res://tests/test_combo_trials.gd
godot --headless --path . --script res://tests/test_frame_data.gd
godot --headless --path . --script res://tests/test_frame_data_real.gd
godot --headless --path . --script res://tests/test_rebinding.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_balance_harness.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_ai_projectile_block.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_ai_advance_jump.gd
godot --headless --path . --script res://tests/test_ai_pressure.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_zoner_blast_pacote2.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_zoner_pacote3.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_zoner_pacote1.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_zoner_pacote4.gd
godot --headless --path . --script res://tests/test_ai_personality.gd
godot --headless --path . --script res://tests/test_trade_simultaneo.gd
godot --headless --path . --script res://tests/test_offset_simetrico.gd
godot --headless --path . --script res://tests/test_fighter_package_validator.gd
godot --headless --path . --script res://tests/test_shoryuken_mash.gd
godot --headless --path . --script res://tests/test_cancel_por_resultado.gd
godot --headless --path . --script res://tests/test_box_authoring.gd
godot --headless --path . --script res://tests/test_validate_cancel.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_determinismo.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_snapshot.gd
godot --headless --fixed-fps 60 --path . --script res://tests/test_fisica_fixa.gd
```

Validadores estáticos (ferramentas, não são testes):

```text
godot --headless --path . --script res://tools/validate_fighters.gd
godot --headless --path . --script res://tools/validate_fighters.gd -- --strict-publication
godot --headless --path . --script res://tools/validate_cancel.gd
```

Harness de balanceamento e fuzz (ferramenta, não é teste):

```text
godot --headless --fixed-fps 60 --path . --script res://tools/run_balance.gd -- --mode=sim --matches=4 --rounds=2 --level=2 --seed=12345
godot --headless --fixed-fps 60 --path . --script res://tools/run_balance.gd -- --mode=matrix --matches=20 --rounds=2 --level=2 --seed=12345
godot --headless --fixed-fps 60 --path . --script res://tools/run_balance.gd -- --mode=fuzz --frames=36000 --seed=12345
```

Saída esperada: 546 checagens combinadas, 0 falhas — Fase B 18, Fase D 5, Fase E 17, comandos 8, hot-reload 7, gravação do dummy 8, núcleo da Fase F 31, wall jump/air dash 18, Combo Trials 19, frame data 42, frame data real 21, rebinding 34, harness de balanceamento 32, block de projétil da IA 14, avanço/pulo da IA 15, pressão da IA 21, blast do Zoner pacote 2 9, pacote 3 14, pacote 1 9, pacote 4 12, personalidade de CPU 11, trade simultâneo 10, offset simétrico 10, validador de pacote 12, mash do shoryuken 15, autoria de caixas 18, cancel por resultado 27, validador de cancel 17, determinismo 14, snapshot 36 e física fixa 22. Detalhes em
[`tests/README.md`](tests/README.md).

Ressalvas: a IA foi validada por teste headless, não em partida longa; o timing do hadouken dela pode precisar de ajuste em jogo. Wall jump/air dash também foram validados por teste, não jogando — a sensação no canto e o tempo grudado na parede ainda precisam de confirmação em jogo. O frame meter/painel de frame data também foi validado headless; legibilidade e posição na tela ainda precisam de confirmação jogando. O rebinding também foi validado headless; apertar as teclas de verdade no painel ainda precisa de confirmação jogando.

## Projetos pesquisados e o que entrou

Pesquisa diária de projetos de jogos de luta comparados com este jogo; só entra o que for aprovado.

- **OmdLab** (https://github.com/omd24/OmdLab) — entrou: hot-reload dos `.tres` de move data no treino. Não usado: editor de animação frame a frame.
- **OpenKumite** (https://github.com/openkumite/openkumite) — entrou: gravação/reprodução de inputs do dummy no treino (F5/F6). Não usado: rollback online e replay determinístico (Fase G, adiada).
- **Ultimate MUGEN** (https://github.com/juninmd/ultimate-mugen) — entrou: Combo Trials no treino (F9/F10). Não usado: modos Arcade/Survival/Tag/Story, marketplace e importação de personagens M.U.G.E.N.
- **Dangal** (https://forum.snapcraft.io/t/dangal-1-0-a-free-native-2d-fighting-game-for-linux/54877) — proposto, aguardando decisão: props destrutíveis/reativos no cenário. Não usado: roster de 10 lutadores, Arcade com história e boss, continues, ultra com cut-in e distribuição.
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
- **DARKLINGS** (https://github.com/kidagine/Darklings-FightingGame) — entrou: determinismo etapas 0+1 (hash de estado por frame com replay provado dos dois lados; projétil no tick de física, relógio por contador de frames, transições de round em frames, RNG cosmético isolado), etapa 2 (frame data real nos `.tres`, animação só exibe), etapa 3 (snapshot/restauração do estado completo) e etapa 4 (física própria em ponto fixo, integração simultânea e detecção AABB/círculo próprias, espelho exato). Proposto, aguardando decisão: prompts dinâmicos por dispositivo lendo o rebinding F12. Não usado: Unity, rollback GGPO/lobby/replay online (etapa 5, só depois da 4 medida), diálogo/vídeos, skins, produto free-to-play. Licença educacional sem uso comercial sem permissão: ideia reimplementada, nada copiado.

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
faltam os outros 4 lutadores e arte própria), e online apenas no fim, se for objetivo.

## Pendências conhecidas

- Sprites de referência não devem ir para uma versão comercial; trocar por
  arte própria ou licenciada antes de publicar. Ver
  [`docs/assets-e-licenca.md`](docs/assets-e-licenca.md).
- Rollback online (etapa 5 do determinismo) ainda não existe: a base
  (hash/replay, frame data real, snapshot/restauração e física própria
  em ponto fixo com espelho exato) está pronta e medida; falta a rede
  (transporte, predição, re-simulação com inputs remotos).
- Ao fechar, a Godot avisa "resources still in use at exit" (scripts com
  referências tipadas cíclicas entre classes). Confirmado na cena principal;
  é só aviso de saída, sem efeito no gameplay. Remover as anotações de tipo
  reduziria o aviso, mas perderia segurança de tipos — não vale a troca.
