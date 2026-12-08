# Plano a partir da versão 2 — jogo-de-luta-gemini-versao-2

Base estudada: repositório público `everton-spak/jogo-de-luta-gemini-versao-2`
(https://github.com/everton-spak/jogo-de-luta-gemini-versao-2), leitura de código
e estrutura em 8 de dezembro de 2026. O repositório não foi executado neste estudo.

## 1. Diagnóstico da versão 2

A versão 2 já é um jogo de luta Godot/GDScript grande e modular:

- 118 scripts GDScript fora de `addons/`, cerca de 9.084 linhas.
- Projeto configurado para Godot 4.7, Forward Plus, 1920x1080.
- Cena principal de cenário com Player1, Opponent, câmera de luta,
  MatchManager e FightHUD.
- Lutador como `CharacterBody2D` (`player/Fighter.gd`) com árvore de componentes
  e FSM raiz injetada recursivamente em duas passagens.
- FSM Dimensional: estados têm dimensões exportadas de postura
  (`stance_dim`: any/ground/air/crouch), força (`strength_dim`: light/heavy)
  e tier de cancelamento (`cancel_tier_dim`: 0 passivo a 4 super).
- FSMs separadas de movimento, ataque, hurt e knockdown, com ataques
  stand/crouch/air leves e pesados, hadouken, tatsumaki, shoryuken, joudan,
  divekick, super throw, block, dizzy, guard broken, wall splat, throw tech,
  thrown, grounded e wakeup.
- `AttackComponent` executa o ciclo startup/active/recovery e concentra a
  lógica padrão dos hooks; cada estado folha guarda os dados do golpe.
- `CancelComponent` é a autoridade de legalidade de cancelamento: janela por
  fase, hierarquia de tier, gatling, self-cancel, hit confirm e limite de
  special-cancels por combo.
- Input em camadas: InputComponent, InputBufferComponent com histórico,
  intérpretes direcional/motion/charge/simultâneo e MoveList com
  Shoryuken/Hadouken/Joudan/Tatsumaki/Dodge/MeterCharge/Normal/Dash/Jump/Crouch.
  A ordem da MoveList define prioridade, com shoryuken antes de hadouken.
- Componentes especializados: postura, projétil, câmera, HUD, debug overlay,
  hitstop, scaling de combo, stun, guard meter, wall splat, VFX, curvas de
  física e IA.
- MatchManager com fases INTRO/FIGHTING/ROUND_OVER/MATCH_OVER, timer de 99,
  rounds para vencer, banners, modo treino com F1 e reinício com R.

Conclusão: a versão 2 deve ser a base principal do jogo. O projeto simples
montado nesta conversa serve só como referência de simulação determinística,
teste automático e snapshot/rollback.

## 2. Pontos fortes para manter

1. **FSM Dimensional por query/payload**: o input gera uma query, a FSM resolve
   o estado folha pela postura/força e o CancelComponent decide se pode.
2. **Separação mecânica x política**: StateMachine encontra e transiciona;
   CancelComponent decide a legalidade.
3. **AttackComponent compartilhado**: um executor de startup/active/recovery
   para todos os golpes, com hooks sobrescrevíveis por estado.
4. **Input em camadas com prioridade explícita** na MoveList.
5. **Componentes especialistas pequenos** em vez de um Fighter gigante.
6. **MatchManager e HUD por sinais**, com modo treino já previsto.
7. **DebugOverlay como autoload** para enxergar estado/caixas durante o teste.

## 3. Riscos e dívidas encontradas na leitura

1. **Sem testes automatizados** no repositório. Qualquer refactor grande fica
   sem rede de segurança.
2. **Versão da engine**: projeto marcado Godot 4.7/Forward Plus. Confirmar a
   versão exata usada por Everton antes de abrir/migrar, para não converter o
   projeto sem querer.
3. **Duplicação de input**: existem `InputBuffer.gd`, `InputBufferComponent.gd`
   e classe `InputBufferV1`. Definir qual é o oficial e aposentar os outros.
4. **Leia-Me desatualizado**: descreve árvores e componentes que não batem
   exatamente com a cena atual. Atualizar ou marcar como histórico.
5. **Muitos estados folha parecidos** (stand/crouch/air x light/heavy x golpe).
   Sem dados centralizados, balancear vira editar dezenas de arquivos/cenas.
6. **Física e colisão da Godot no núcleo** (`CharacterBody2D`,
   `move_and_slide`, `Area2D.area_entered`): ótimo para jogo local, mas não é
   determinístico para replay/rollback online sem uma camada própria.
7. **Hit confirm de projétil pendente**: o próprio CancelComponent registra
   TODO para o projétil avisar que conectou.
8. **Assets e addons pesados**: pasta de sprites com milhares de arquivos e
   addon com binários de várias plataformas. Sprites de personagem conhecido
   não devem ir para uma versão comercial; trocar por arte própria/licenciada
   antes de publicar.
9. **Nomes com grafia mista** (Dimensional, Moviment, Proximiy, Trow) e pastas
   com espaços: funcionam, mas renomear exige cuidado com UIDs e referências
   de cena; fazer só com teste antes/depois.

## 4. Plano de desenvolvimento a partir da versão 2

### Fase A — Congelar e medir a base

- Confirmar a versão exata da Godot usada no projeto.
- Rodar a versão 2 sem alterar nada e registrar: abre, luta, especiais por
  postura, cancelamentos, KO, revanche e modo treino.
- Criar checklist manual de regressão com os golpes stand/crouch/air.
- Não renomear pastas/classes nesta fase.

Critério de saída: lista objetiva do que funciona e do que quebra hoje.

### Fase B — Rede de segurança

- Adicionar teste headless mínimo, inspirado no teste do projeto simples:
  instanciar a cena, avançar frames de física e verificar estados/vida.
- Teste específico do problema histórico da versão 1: especial agachado
  precisa sair como crouch, não como stand.
- Teste de prioridade de input: 623 não pode virar hadouken.
- Teste de cancel: normal -> special permitido; special -> normal barrado.

Critério de saída: um comando roda os testes e falha quando algo quebra.

### Fase C — Limpeza sem mudar gameplay

- Escolher o InputBuffer oficial e remover/arquivar duplicados.
- Atualizar o Leia-Me para a árvore real de `scenes/player.tscn`.
- Documentar a ordem de prioridade da MoveList e as dimensões da FSM.
- Separar assets de referência de assets do jogo.

Critério de saída: mesma checklist da Fase A passando, com menos duplicação.

### Fase D — Dados de golpe centralizados

- Criar um Resource de dados por golpe (frame data, dano, stun, caixas,
  tier, postura, força) e fazer os estados folha lerem dele.
- Manter AttackComponent como executor; o estado vira configuração + hooks
  especiais apenas quando necessário.
- Gerar tabela de frame data a partir dos Resources para balanceamento.

Critério de saída: mudar dano/startup de um golpe é editar um Resource,
não caçar script/cena.

### Fase E — Completar sistemas já começados

- Hit confirm de projétil no CancelComponent.
- Revisar throw/super throw/throw tech como sistema completo.
- Fechar guard meter, stun/dizzy e wall splat com regras claras e HUD.
- IA usando o mesmo caminho de input do jogador, sem atalhos na FSM.
- Modo treino completo: dummy configurável, reset de posição, exibição de
  frame data e vantagem.

Critério de saída: todos os sistemas presentes na árvore têm regra, HUD e
teste manual registrado.

### Fase F — Conteúdo e apresentação

- Segundo personagem reaproveitando componentes e FSM, mudando dados,
  animações e MoveList.
- Seleção de personagem/cenário, menus, pausa e remapeamento de controles.
- Arte própria/licenciada substituindo sprites de referência.
- Som e VFX por eventos, sem acoplar regra de combate.

Critério de saída: luta completa menu -> seleção -> luta -> resultado ->
revanche, com 2 personagens.

### Fase G — Online/replay, só se for objetivo

- Antes de rollback: registrar inputs por frame e reproduzir uma luta.
- Medir onde a física/Area2D diverge entre execuções.
- Decidir entre manter CharacterBody2D com sincronização simples ou criar
  camada determinística própria para o núcleo, reaproveitando a ideia do
  projeto simples desta conversa.

Critério de saída: replay de inputs reproduz a mesma luta; só então rollback.

## 5. Próximo passo imediato

Everton confirmou em 8 de dezembro de 2026 que usa a Godot 4.6 na versão 2,
embora o `project.godot` esteja marcado como 4.7. Com autorização dele, a
versão 2 foi importada e executada em Godot 4.6 headless numa cópia de teste:
rodou 600 frames sem erro de script, com o mapa global de 64 estados montado
para os dois lutadores; restaram apenas avisos de recursos ainda em uso ao
fechar. Com esse resultado, a Fase B cria os testes que protegem o resto
do plano.
