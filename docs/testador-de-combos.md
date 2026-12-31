# Testador de combos existentes (grafo de cancels)

Gerado por `tools/combo_tester.gd` executando as rotas do grafo (`tools/combo_graph.gd`) na simulacao real: caixas, fisica, hitstun e politica de cancel de verdade. Entra direto nos estados (sem motion/charge de input), cancel no frame mais cedo apos o contato, defensor parado salvo na amostra de block. Nao cria combo novo: so diagnostica os que ja existem. Regenere com `godot --headless --fixed-fps 600 --path . --script res://tools/run_combo_tester.gd -- --out=docs/testador-de-combos.md`.

## balanced atacando zoner

Rotas executaveis de hit profundidade 2 a 150px (aereas a 220px de altura): 198 rotas, 157 combos de verdade, 2 conectaram sem ser combo (defensor ja livre), 39 quebraram.

### Rotas que pegam (combo de verdade)

- AirLightKick -> AirDivekickHeavy: AirLightKick pegou (frame 9, espacamento 150px, dano 52); AirDivekickHeavy pegou (frame 11, espacamento 124px, dano 79) [cancel no frame +0, espacamento 150px]
- AirLightKick -> AirDivekickLight: AirLightKick pegou (frame 9, espacamento 150px, dano 52); AirDivekickLight pegou (frame 11, espacamento 134px, dano 56) [cancel no frame +0, espacamento 150px]
- AirLightKick -> AirHeavyKick: AirLightKick pegou (frame 9, espacamento 150px, dano 52); AirHeavyKick pegou (frame 11, espacamento 157px, dano 68) [cancel no frame +0, espacamento 150px]
- AirLightKick -> AirHeavyPunch: AirLightKick pegou (frame 9, espacamento 150px, dano 52); AirHeavyPunch pegou (frame 11, espacamento 157px, dano 68) [cancel no frame +0, espacamento 150px]
- AirLightKick -> AirTatsumakiHeavy: AirLightKick pegou (frame 9, espacamento 150px, dano 52); AirTatsumakiHeavy pegou (frame 19, espacamento 110px, dano 94) [cancel no frame +0, espacamento 150px]
- AirLightKick -> AirTatsumakiLight: AirLightKick pegou (frame 9, espacamento 150px, dano 52); AirTatsumakiLight pegou (frame 21, espacamento 110px, dano 68) [cancel no frame +0, espacamento 150px]
- CrouchHadoukenHeavy -> SuperThrowState: CrouchHadoukenHeavy pegou (frame 32, espacamento 150px, dano 103); SuperThrowState pegou (frame 9, espacamento 140px, dano 180) [cancel no frame +0, espacamento 150px]
- CrouchHadoukenLight -> SuperThrowState: CrouchHadoukenLight pegou (frame 32, espacamento 150px, dano 71); SuperThrowState pegou (frame 10, espacamento 142px, dano 180) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> CrouchHadoukenHeavy: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 85); CrouchHadoukenHeavy pegou (frame 38, espacamento 110px, dano 103) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> CrouchHadoukenLight: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 85); CrouchHadoukenLight pegou (frame 38, espacamento 110px, dano 71) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> CrouchTatsumakiHeavy: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 85); CrouchTatsumakiHeavy pegou (frame 11, espacamento 110px, dano 94) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> CrouchTatsumakiLight: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 85); CrouchTatsumakiLight pegou (frame 11, espacamento 110px, dano 68) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> HybridDashState: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 85); HybridDashState pegou (frame 11, espacamento 110px, dano 53) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> NormalThrowState: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 85); NormalThrowState pegou (frame 11, espacamento 137px, dano 120) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> ShoryukenHeavy: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 85); ShoryukenHeavy pegou (frame 45, espacamento 110px, dano 132) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> ShoryukenLight: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 85); ShoryukenLight pegou (frame 35, espacamento 110px, dano 99) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> StandHadoukenHeavy: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 85); StandHadoukenHeavy pegou (frame 38, espacamento 110px, dano 103) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> StandHadoukenLight: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 85); StandHadoukenLight pegou (frame 38, espacamento 110px, dano 71) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> StandJoudanHeavy: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 85); StandJoudanHeavy pegou (frame 11, espacamento 110px, dano 98) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> StandJoudanLight: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 85); StandJoudanLight pegou (frame 11, espacamento 110px, dano 71) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> StandTatsumakiHeavy: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 85); StandTatsumakiHeavy pegou (frame 11, espacamento 110px, dano 94) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> StandTatsumakiLight: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 85); StandTatsumakiLight pegou (frame 11, espacamento 110px, dano 68) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> SuperThrowState: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 85); SuperThrowState pegou (frame 11, espacamento 137px, dano 180) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> CrouchHadoukenHeavy: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 89); CrouchHadoukenHeavy pegou (frame 38, espacamento 190px, dano 83) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> CrouchHadoukenLight: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 89); CrouchHadoukenLight pegou (frame 38, espacamento 190px, dano 56) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> CrouchTatsumakiHeavy: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 89); CrouchTatsumakiHeavy pegou (frame 11, espacamento 117px, dano 94) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> CrouchTatsumakiLight: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 89); CrouchTatsumakiLight pegou (frame 11, espacamento 126px, dano 68) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> HybridDashState: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 89); HybridDashState pegou (frame 11, espacamento 127px, dano 53) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> ShoryukenHeavy: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 89); ShoryukenHeavy pegou (frame 36, espacamento 111px, dano 105) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> ShoryukenLight: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 89); ShoryukenLight pegou (frame 30, espacamento 112px, dano 79) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> StandHadoukenHeavy: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 89); StandHadoukenHeavy pegou (frame 38, espacamento 190px, dano 83) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> StandHadoukenLight: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 89); StandHadoukenLight pegou (frame 38, espacamento 190px, dano 56) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> StandJoudanHeavy: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 89); StandJoudanHeavy pegou (frame 11, espacamento 117px, dano 98) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> StandJoudanLight: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 89); StandJoudanLight pegou (frame 11, espacamento 117px, dano 71) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> StandTatsumakiHeavy: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 89); StandTatsumakiHeavy pegou (frame 11, espacamento 117px, dano 94) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> StandTatsumakiLight: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 89); StandTatsumakiLight pegou (frame 11, espacamento 126px, dano 68) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> CrouchHadoukenHeavy: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); CrouchHadoukenHeavy pegou (frame 38, espacamento 158px, dano 103) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> CrouchHadoukenLight: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); CrouchHadoukenLight pegou (frame 38, espacamento 158px, dano 71) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> CrouchHeavyKick: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); CrouchHeavyKick pegou (frame 11, espacamento 156px, dano 68) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> CrouchHeavyPunch: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); CrouchHeavyPunch pegou (frame 11, espacamento 156px, dano 71) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> CrouchLightPunch: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); CrouchLightPunch pegou (frame 11, espacamento 156px, dano 30) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> CrouchTatsumakiHeavy: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); CrouchTatsumakiHeavy pegou (frame 11, espacamento 112px, dano 94) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> CrouchTatsumakiLight: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); CrouchTatsumakiLight pegou (frame 11, espacamento 121px, dano 68) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> HybridDashState: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); HybridDashState pegou (frame 11, espacamento 122px, dano 53) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> ShoryukenHeavy: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); ShoryukenHeavy pegou (frame 49, espacamento 110px, dano 132) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> ShoryukenLight: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); ShoryukenLight pegou (frame 37, espacamento 110px, dano 99) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> StandHadoukenHeavy: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); StandHadoukenHeavy pegou (frame 38, espacamento 158px, dano 103) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> StandHadoukenLight: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); StandHadoukenLight pegou (frame 38, espacamento 158px, dano 71) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> StandHeavyKick: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); StandHeavyKick pegou (frame 11, espacamento 156px, dano 71) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> StandHeavyPunch: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); StandHeavyPunch pegou (frame 11, espacamento 156px, dano 68) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> StandJoudanHeavy: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); StandJoudanHeavy pegou (frame 11, espacamento 112px, dano 98) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> StandJoudanLight: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); StandJoudanLight pegou (frame 11, espacamento 112px, dano 71) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> StandLightKick: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); StandLightKick pegou (frame 11, espacamento 156px, dano 38) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> StandLightPunch: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); StandLightPunch pegou (frame 11, espacamento 156px, dano 34) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> StandTatsumakiHeavy: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); StandTatsumakiHeavy pegou (frame 11, espacamento 112px, dano 94) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> StandTatsumakiLight: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); StandTatsumakiLight pegou (frame 11, espacamento 121px, dano 68) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> CrouchHadoukenHeavy: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); CrouchHadoukenHeavy pegou (frame 38, espacamento 156px, dano 103) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> CrouchHadoukenLight: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); CrouchHadoukenLight pegou (frame 38, espacamento 156px, dano 71) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> CrouchHeavyKick: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); CrouchHeavyKick pegou (frame 11, espacamento 155px, dano 68) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> CrouchHeavyPunch: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); CrouchHeavyPunch pegou (frame 11, espacamento 155px, dano 71) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> CrouchLightKick: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); CrouchLightKick pegou (frame 11, espacamento 155px, dano 34) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> CrouchLightPunch: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); CrouchLightPunch pegou (frame 11, espacamento 155px, dano 30) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> CrouchTatsumakiHeavy: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); CrouchTatsumakiHeavy pegou (frame 11, espacamento 112px, dano 94) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> CrouchTatsumakiLight: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); CrouchTatsumakiLight pegou (frame 11, espacamento 120px, dano 68) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> HybridDashState: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); HybridDashState pegou (frame 11, espacamento 122px, dano 53) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> ShoryukenHeavy: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); ShoryukenHeavy pegou (frame 49, espacamento 110px, dano 132) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> ShoryukenLight: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); ShoryukenLight pegou (frame 38, espacamento 110px, dano 99) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> StandHadoukenHeavy: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); StandHadoukenHeavy pegou (frame 38, espacamento 156px, dano 103) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> StandHadoukenLight: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); StandHadoukenLight pegou (frame 38, espacamento 156px, dano 71) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> StandHeavyKick: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); StandHeavyKick pegou (frame 11, espacamento 155px, dano 71) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> StandHeavyPunch: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); StandHeavyPunch pegou (frame 11, espacamento 155px, dano 68) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> StandJoudanHeavy: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); StandJoudanHeavy pegou (frame 11, espacamento 112px, dano 98) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> StandJoudanLight: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); StandJoudanLight pegou (frame 11, espacamento 112px, dano 71) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> StandLightKick: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); StandLightKick pegou (frame 11, espacamento 155px, dano 38) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> StandLightPunch: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); StandLightPunch pegou (frame 11, espacamento 155px, dano 34) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> StandTatsumakiHeavy: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); StandTatsumakiHeavy pegou (frame 11, espacamento 112px, dano 94) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> StandTatsumakiLight: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); StandTatsumakiLight pegou (frame 11, espacamento 120px, dano 68) [cancel no frame +0, espacamento 150px]
- CrouchTatsumakiHeavy -> SuperThrowState: CrouchTatsumakiHeavy pegou (frame 4, espacamento 110px, dano 118); SuperThrowState pegou (frame 11, espacamento 110px, dano 180) [cancel no frame +0, espacamento 110px]
- CrouchTatsumakiLight -> SuperThrowState: CrouchTatsumakiLight pegou (frame 4, espacamento 115px, dano 85); SuperThrowState pegou (frame 11, espacamento 110px, dano 180) [cancel no frame +0, espacamento 115px]
- HybridDashState -> SuperThrowState: HybridDashState pegou (frame 4, espacamento 117px, dano 66); SuperThrowState pegou (frame 11, espacamento 133px, dano 180) [cancel no frame +0, espacamento 117px]
- ShoryukenHeavy -> SuperThrowState: ShoryukenHeavy pegou (frame 43, espacamento 110px, dano 132); SuperThrowState pegou (frame 11, espacamento 126px, dano 180) [cancel no frame +0, espacamento 110px]
- ShoryukenLight -> SuperThrowState: ShoryukenLight pegou (frame 32, espacamento 110px, dano 99); SuperThrowState pegou (frame 11, espacamento 124px, dano 180) [cancel no frame +0, espacamento 110px]
- StandHadoukenHeavy -> SuperThrowState: StandHadoukenHeavy pegou (frame 32, espacamento 150px, dano 103); SuperThrowState pegou (frame 9, espacamento 140px, dano 180) [cancel no frame +0, espacamento 150px]
- StandHadoukenLight -> SuperThrowState: StandHadoukenLight pegou (frame 32, espacamento 150px, dano 71); SuperThrowState pegou (frame 10, espacamento 142px, dano 180) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> CrouchHadoukenHeavy: StandHeavyKick pegou (frame 4, espacamento 150px, dano 89); CrouchHadoukenHeavy pegou (frame 38, espacamento 122px, dano 103) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> CrouchHadoukenLight: StandHeavyKick pegou (frame 4, espacamento 150px, dano 89); CrouchHadoukenLight pegou (frame 38, espacamento 122px, dano 71) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> CrouchTatsumakiHeavy: StandHeavyKick pegou (frame 4, espacamento 150px, dano 89); CrouchTatsumakiHeavy pegou (frame 11, espacamento 110px, dano 94) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> CrouchTatsumakiLight: StandHeavyKick pegou (frame 4, espacamento 150px, dano 89); CrouchTatsumakiLight pegou (frame 11, espacamento 110px, dano 68) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> HybridDashState: StandHeavyKick pegou (frame 4, espacamento 150px, dano 89); HybridDashState pegou (frame 11, espacamento 110px, dano 53) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> NormalThrowState: StandHeavyKick pegou (frame 4, espacamento 150px, dano 89); NormalThrowState pegou (frame 11, espacamento 135px, dano 120) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> ShoryukenHeavy: StandHeavyKick pegou (frame 4, espacamento 150px, dano 89); ShoryukenHeavy pegou (frame 56, espacamento 110px, dano 132) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> ShoryukenLight: StandHeavyKick pegou (frame 4, espacamento 150px, dano 89); ShoryukenLight pegou (frame 46, espacamento 110px, dano 99) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> StandHadoukenHeavy: StandHeavyKick pegou (frame 4, espacamento 150px, dano 89); StandHadoukenHeavy pegou (frame 38, espacamento 122px, dano 103) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> StandHadoukenLight: StandHeavyKick pegou (frame 4, espacamento 150px, dano 89); StandHadoukenLight pegou (frame 38, espacamento 122px, dano 71) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> StandJoudanHeavy: StandHeavyKick pegou (frame 4, espacamento 150px, dano 89); StandJoudanHeavy pegou (frame 11, espacamento 110px, dano 98) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> StandJoudanLight: StandHeavyKick pegou (frame 4, espacamento 150px, dano 89); StandJoudanLight pegou (frame 11, espacamento 110px, dano 71) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> StandTatsumakiHeavy: StandHeavyKick pegou (frame 4, espacamento 150px, dano 89); StandTatsumakiHeavy pegou (frame 11, espacamento 110px, dano 94) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> StandTatsumakiLight: StandHeavyKick pegou (frame 4, espacamento 150px, dano 89); StandTatsumakiLight pegou (frame 11, espacamento 110px, dano 68) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> SuperThrowState: StandHeavyKick pegou (frame 4, espacamento 150px, dano 89); SuperThrowState pegou (frame 11, espacamento 135px, dano 180) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> CrouchHadoukenHeavy: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 85); CrouchHadoukenHeavy pegou (frame 38, espacamento 173px, dano 103) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> CrouchHadoukenLight: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 85); CrouchHadoukenLight pegou (frame 38, espacamento 173px, dano 71) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> CrouchTatsumakiHeavy: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 85); CrouchTatsumakiHeavy pegou (frame 11, espacamento 120px, dano 94) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> CrouchTatsumakiLight: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 85); CrouchTatsumakiLight pegou (frame 11, espacamento 128px, dano 68) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> HybridDashState: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 85); HybridDashState pegou (frame 11, espacamento 130px, dano 53) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> ShoryukenHeavy: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 85); ShoryukenHeavy pegou (frame 46, espacamento 110px, dano 132) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> ShoryukenLight: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 85); ShoryukenLight pegou (frame 34, espacamento 110px, dano 99) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> StandHadoukenHeavy: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 85); StandHadoukenHeavy pegou (frame 38, espacamento 173px, dano 103) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> StandHadoukenLight: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 85); StandHadoukenLight pegou (frame 38, espacamento 173px, dano 71) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> StandJoudanHeavy: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 85); StandJoudanHeavy pegou (frame 11, espacamento 120px, dano 98) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> StandJoudanLight: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 85); StandJoudanLight pegou (frame 11, espacamento 120px, dano 71) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> StandTatsumakiHeavy: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 85); StandTatsumakiHeavy pegou (frame 11, espacamento 120px, dano 94) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> StandTatsumakiLight: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 85); StandTatsumakiLight pegou (frame 11, espacamento 128px, dano 68) [cancel no frame +0, espacamento 150px]
- StandJoudanHeavy -> SuperThrowState: StandJoudanHeavy pegou (frame 4, espacamento 110px, dano 122); SuperThrowState pegou (frame 11, espacamento 110px, dano 180) [cancel no frame +0, espacamento 110px]
- StandJoudanLight -> SuperThrowState: StandJoudanLight pegou (frame 4, espacamento 110px, dano 89); SuperThrowState pegou (frame 11, espacamento 110px, dano 180) [cancel no frame +0, espacamento 110px]
- StandLightKick -> CrouchHadoukenHeavy: StandLightKick pegou (frame 4, espacamento 150px, dano 47); CrouchHadoukenHeavy pegou (frame 38, espacamento 159px, dano 103) [cancel no frame +0, espacamento 150px]
- StandLightKick -> CrouchHadoukenLight: StandLightKick pegou (frame 4, espacamento 150px, dano 47); CrouchHadoukenLight pegou (frame 38, espacamento 159px, dano 71) [cancel no frame +0, espacamento 150px]
- StandLightKick -> CrouchHeavyKick: StandLightKick pegou (frame 4, espacamento 150px, dano 47); CrouchHeavyKick pegou (frame 11, espacamento 157px, dano 68) [cancel no frame +0, espacamento 150px]
- StandLightKick -> CrouchHeavyPunch: StandLightKick pegou (frame 4, espacamento 150px, dano 47); CrouchHeavyPunch pegou (frame 11, espacamento 157px, dano 71) [cancel no frame +0, espacamento 150px]
- StandLightKick -> CrouchLightKick: StandLightKick pegou (frame 4, espacamento 150px, dano 47); CrouchLightKick pegou (frame 11, espacamento 157px, dano 34) [cancel no frame +0, espacamento 150px]
- StandLightKick -> CrouchLightPunch: StandLightKick pegou (frame 4, espacamento 150px, dano 47); CrouchLightPunch pegou (frame 11, espacamento 157px, dano 30) [cancel no frame +0, espacamento 150px]
- StandLightKick -> CrouchTatsumakiHeavy: StandLightKick pegou (frame 4, espacamento 150px, dano 47); CrouchTatsumakiHeavy pegou (frame 11, espacamento 113px, dano 94) [cancel no frame +0, espacamento 150px]
- StandLightKick -> CrouchTatsumakiLight: StandLightKick pegou (frame 4, espacamento 150px, dano 47); CrouchTatsumakiLight pegou (frame 11, espacamento 122px, dano 68) [cancel no frame +0, espacamento 150px]
- StandLightKick -> HybridDashState: StandLightKick pegou (frame 4, espacamento 150px, dano 47); HybridDashState pegou (frame 11, espacamento 123px, dano 53) [cancel no frame +0, espacamento 150px]
- StandLightKick -> ShoryukenHeavy: StandLightKick pegou (frame 4, espacamento 150px, dano 47); ShoryukenHeavy pegou (frame 49, espacamento 110px, dano 132) [cancel no frame +0, espacamento 150px]
- StandLightKick -> ShoryukenLight: StandLightKick pegou (frame 4, espacamento 150px, dano 47); ShoryukenLight pegou (frame 37, espacamento 110px, dano 99) [cancel no frame +0, espacamento 150px]
- StandLightKick -> StandHadoukenHeavy: StandLightKick pegou (frame 4, espacamento 150px, dano 47); StandHadoukenHeavy pegou (frame 38, espacamento 159px, dano 103) [cancel no frame +0, espacamento 150px]
- StandLightKick -> StandHadoukenLight: StandLightKick pegou (frame 4, espacamento 150px, dano 47); StandHadoukenLight pegou (frame 38, espacamento 159px, dano 71) [cancel no frame +0, espacamento 150px]
- StandLightKick -> StandHeavyKick: StandLightKick pegou (frame 4, espacamento 150px, dano 47); StandHeavyKick pegou (frame 11, espacamento 157px, dano 71) [cancel no frame +0, espacamento 150px]
- StandLightKick -> StandHeavyPunch: StandLightKick pegou (frame 4, espacamento 150px, dano 47); StandHeavyPunch pegou (frame 11, espacamento 157px, dano 68) [cancel no frame +0, espacamento 150px]
- StandLightKick -> StandJoudanHeavy: StandLightKick pegou (frame 4, espacamento 150px, dano 47); StandJoudanHeavy pegou (frame 11, espacamento 113px, dano 98) [cancel no frame +0, espacamento 150px]
- StandLightKick -> StandJoudanLight: StandLightKick pegou (frame 4, espacamento 150px, dano 47); StandJoudanLight pegou (frame 11, espacamento 113px, dano 71) [cancel no frame +0, espacamento 150px]
- StandLightKick -> StandLightPunch: StandLightKick pegou (frame 4, espacamento 150px, dano 47); StandLightPunch pegou (frame 11, espacamento 157px, dano 34) [cancel no frame +0, espacamento 150px]
- StandLightKick -> StandTatsumakiHeavy: StandLightKick pegou (frame 4, espacamento 150px, dano 47); StandTatsumakiHeavy pegou (frame 11, espacamento 113px, dano 94) [cancel no frame +0, espacamento 150px]
- StandLightKick -> StandTatsumakiLight: StandLightKick pegou (frame 4, espacamento 150px, dano 47); StandTatsumakiLight pegou (frame 11, espacamento 122px, dano 68) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> CrouchHadoukenHeavy: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); CrouchHadoukenHeavy pegou (frame 38, espacamento 158px, dano 103) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> CrouchHadoukenLight: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); CrouchHadoukenLight pegou (frame 38, espacamento 158px, dano 71) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> CrouchHeavyKick: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); CrouchHeavyKick pegou (frame 11, espacamento 156px, dano 68) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> CrouchHeavyPunch: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); CrouchHeavyPunch pegou (frame 11, espacamento 156px, dano 71) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> CrouchLightKick: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); CrouchLightKick pegou (frame 11, espacamento 156px, dano 34) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> CrouchLightPunch: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); CrouchLightPunch pegou (frame 11, espacamento 156px, dano 30) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> CrouchTatsumakiHeavy: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); CrouchTatsumakiHeavy pegou (frame 11, espacamento 112px, dano 94) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> CrouchTatsumakiLight: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); CrouchTatsumakiLight pegou (frame 11, espacamento 121px, dano 68) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> HybridDashState: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); HybridDashState pegou (frame 11, espacamento 122px, dano 53) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> ShoryukenHeavy: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); ShoryukenHeavy pegou (frame 49, espacamento 110px, dano 132) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> ShoryukenLight: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); ShoryukenLight pegou (frame 37, espacamento 110px, dano 99) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> StandHadoukenHeavy: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); StandHadoukenHeavy pegou (frame 38, espacamento 158px, dano 103) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> StandHadoukenLight: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); StandHadoukenLight pegou (frame 38, espacamento 158px, dano 71) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> StandHeavyKick: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); StandHeavyKick pegou (frame 11, espacamento 156px, dano 71) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> StandHeavyPunch: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); StandHeavyPunch pegou (frame 11, espacamento 156px, dano 68) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> StandJoudanHeavy: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); StandJoudanHeavy pegou (frame 11, espacamento 112px, dano 98) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> StandJoudanLight: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); StandJoudanLight pegou (frame 11, espacamento 112px, dano 71) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> StandLightKick: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); StandLightKick pegou (frame 11, espacamento 156px, dano 38) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> StandLightPunch: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); StandLightPunch pegou (frame 11, espacamento 156px, dano 34) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> StandTatsumakiHeavy: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); StandTatsumakiHeavy pegou (frame 11, espacamento 112px, dano 94) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> StandTatsumakiLight: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); StandTatsumakiLight pegou (frame 11, espacamento 121px, dano 68) [cancel no frame +0, espacamento 150px]
- StandTatsumakiHeavy -> SuperThrowState: StandTatsumakiHeavy pegou (frame 4, espacamento 110px, dano 118); SuperThrowState pegou (frame 11, espacamento 110px, dano 180) [cancel no frame +0, espacamento 110px]
- StandTatsumakiLight -> SuperThrowState: StandTatsumakiLight pegou (frame 4, espacamento 115px, dano 85); SuperThrowState pegou (frame 11, espacamento 110px, dano 180) [cancel no frame +0, espacamento 115px]

### Rotas que conectam mas nao sao combo

- CrouchLightKick -> CrouchLightKick: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); CrouchLightKick pegou (frame 4, espacamento 158px, dano 42) [link no frame +33, espacamento 158px] defensor ja livre
- StandLightKick -> StandLightKick: StandLightKick pegou (frame 4, espacamento 150px, dano 47); StandLightKick pegou (frame 4, espacamento 159px, dano 47) [link no frame +45, espacamento 159px] defensor ja livre

### Rotas que quebram (diagnostico)

- AirHeavyKick -> AirDivekickHeavy: AirHeavyKick whiff: passou_por_baixo (hitbox passou 7px por cima da hurtbox; espacamento final 150px)
- AirHeavyKick -> AirDivekickLight: AirHeavyKick whiff: passou_por_baixo (hitbox passou 7px por cima da hurtbox; espacamento final 150px)
- AirHeavyKick -> AirHadoukenHeavy: AirHeavyKick whiff: passou_por_baixo (hitbox passou 7px por cima da hurtbox; espacamento final 150px)
- AirHeavyKick -> AirHadoukenLight: AirHeavyKick whiff: passou_por_baixo (hitbox passou 7px por cima da hurtbox; espacamento final 150px)
- AirHeavyKick -> AirTatsumakiHeavy: AirHeavyKick whiff: passou_por_baixo (hitbox passou 7px por cima da hurtbox; espacamento final 150px)
- AirHeavyKick -> AirTatsumakiLight: AirHeavyKick whiff: passou_por_baixo (hitbox passou 7px por cima da hurtbox; espacamento final 150px)
- AirHeavyPunch -> AirDivekickHeavy: AirHeavyPunch whiff: passou_por_baixo (hitbox passou 45px por cima da hurtbox; espacamento final 150px)
- AirHeavyPunch -> AirDivekickLight: AirHeavyPunch whiff: passou_por_baixo (hitbox passou 45px por cima da hurtbox; espacamento final 150px)
- AirHeavyPunch -> AirHadoukenHeavy: AirHeavyPunch whiff: passou_por_baixo (hitbox passou 45px por cima da hurtbox; espacamento final 150px)
- AirHeavyPunch -> AirHadoukenLight: AirHeavyPunch whiff: passou_por_baixo (hitbox passou 45px por cima da hurtbox; espacamento final 150px)
- AirHeavyPunch -> AirTatsumakiHeavy: AirHeavyPunch whiff: passou_por_baixo (hitbox passou 45px por cima da hurtbox; espacamento final 150px)
- AirHeavyPunch -> AirTatsumakiLight: AirHeavyPunch whiff: passou_por_baixo (hitbox passou 45px por cima da hurtbox; espacamento final 150px)
- AirLightKick -> AirHadoukenHeavy: AirLightKick pegou (frame 9, espacamento 150px, dano 52); AirHadoukenHeavy whiff: sem_ativacao (golpe terminou/pousou antes de ativar; espacamento final 160px)
- AirLightKick -> AirHadoukenLight: AirLightKick pegou (frame 9, espacamento 150px, dano 52); AirHadoukenLight whiff: sem_ativacao (golpe terminou/pousou antes de ativar; espacamento final 160px)
- AirLightKick -> AirLightKick: AirLightKick pegou (frame 9, espacamento 150px, dano 52); AirLightKick whiff: sem_ativacao (golpe terminou/pousou antes de ativar; espacamento final 160px)
- AirLightKick -> AirLightPunch: AirLightKick pegou (frame 9, espacamento 150px, dano 52); AirLightPunch whiff: passou_por_baixo (hitbox passou 82px por cima da hurtbox; espacamento final 160px)
- AirLightPunch -> AirDivekickHeavy: AirLightPunch whiff: passou_por_baixo (hitbox passou 143px por cima da hurtbox; espacamento final 150px)
- AirLightPunch -> AirDivekickLight: AirLightPunch whiff: passou_por_baixo (hitbox passou 143px por cima da hurtbox; espacamento final 150px)
- AirLightPunch -> AirHadoukenHeavy: AirLightPunch whiff: passou_por_baixo (hitbox passou 143px por cima da hurtbox; espacamento final 150px)
- AirLightPunch -> AirHadoukenLight: AirLightPunch whiff: passou_por_baixo (hitbox passou 143px por cima da hurtbox; espacamento final 150px)
- AirLightPunch -> AirHeavyKick: AirLightPunch whiff: passou_por_baixo (hitbox passou 143px por cima da hurtbox; espacamento final 150px)
- AirLightPunch -> AirHeavyPunch: AirLightPunch whiff: passou_por_baixo (hitbox passou 143px por cima da hurtbox; espacamento final 150px)
- AirLightPunch -> AirLightKick: AirLightPunch whiff: passou_por_baixo (hitbox passou 143px por cima da hurtbox; espacamento final 150px)
- AirLightPunch -> AirLightPunch: AirLightPunch whiff: passou_por_baixo (hitbox passou 143px por cima da hurtbox; espacamento final 150px)
- AirLightPunch -> AirTatsumakiHeavy: AirLightPunch whiff: passou_por_baixo (hitbox passou 143px por cima da hurtbox; espacamento final 150px)
- AirLightPunch -> AirTatsumakiLight: AirLightPunch whiff: passou_por_baixo (hitbox passou 143px por cima da hurtbox; espacamento final 150px)
- CrouchHeavyPunch -> NormalThrowState: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 89); NormalThrowState whiff: muito_separado (faltaram 16px pra hitbox encostar; espacamento final 190px)
- CrouchHeavyPunch -> SuperThrowState: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 89); SuperThrowState whiff: muito_separado (faltaram 16px pra hitbox encostar; espacamento final 190px)
- CrouchLightKick -> NormalThrowState: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); NormalThrowState whiff: muito_separado (faltaram 12px pra hitbox encostar; espacamento final 158px)
- CrouchLightKick -> SuperThrowState: CrouchLightKick pegou (frame 4, espacamento 150px, dano 42); SuperThrowState whiff: muito_separado (faltaram 12px pra hitbox encostar; espacamento final 158px)
- CrouchLightPunch -> NormalThrowState: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); NormalThrowState whiff: muito_separado (faltaram 12px pra hitbox encostar; espacamento final 156px)
- CrouchLightPunch -> SuperThrowState: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 38); SuperThrowState whiff: muito_separado (faltaram 12px pra hitbox encostar; espacamento final 156px)
- NormalThrowState -> SuperThrowState: NormalThrowState whiff: muito_separado (faltaram 8px pra hitbox encostar; espacamento final 150px)
- StandHeavyPunch -> NormalThrowState: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 85); NormalThrowState whiff: muito_separado (faltaram 18px pra hitbox encostar; espacamento final 173px)
- StandHeavyPunch -> SuperThrowState: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 85); SuperThrowState whiff: muito_separado (faltaram 18px pra hitbox encostar; espacamento final 173px)
- StandLightKick -> NormalThrowState: StandLightKick pegou (frame 4, espacamento 150px, dano 47); NormalThrowState whiff: muito_separado (faltaram 13px pra hitbox encostar; espacamento final 159px)
- StandLightKick -> SuperThrowState: StandLightKick pegou (frame 4, espacamento 150px, dano 47); SuperThrowState whiff: muito_separado (faltaram 13px pra hitbox encostar; espacamento final 159px)
- StandLightPunch -> NormalThrowState: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); NormalThrowState whiff: muito_separado (faltaram 12px pra hitbox encostar; espacamento final 158px)
- StandLightPunch -> SuperThrowState: StandLightPunch pegou (frame 4, espacamento 150px, dano 42); SuperThrowState whiff: muito_separado (faltaram 12px pra hitbox encostar; espacamento final 158px)

### Varredura de distancia do golpe de abertura

Distancia inicial entre origens; pegou = contato limpo no defensor parado.

- CrouchHadoukenHeavy: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- CrouchHadoukenLight: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- CrouchHeavyKick: 110px pegou; 180px pegou; 260px pegou; 340px muito_separado
- CrouchHeavyPunch: 110px pegou; 180px pegou; 260px muito_separado; 340px muito_separado
- CrouchLightKick: 110px pegou; 180px pegou; 260px pegou; 340px muito_separado
- CrouchLightPunch: 110px pegou; 180px pegou; 260px muito_separado; 340px muito_separado
- CrouchTatsumakiHeavy: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- CrouchTatsumakiLight: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- HybridDashState: 110px pegou; 180px pegou; 260px pegou; 340px muito_separado
- NormalThrowState: 110px pegou; 180px muito_separado; 260px muito_separado; 340px muito_separado
- ShoryukenHeavy: 110px pegou; 180px pegou; 260px pegou; 340px muito_separado
- ShoryukenLight: 110px pegou; 180px pegou; 260px pegou; 340px muito_separado
- StandHadoukenHeavy: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- StandHadoukenLight: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- StandHeavyKick: 110px pegou; 180px pegou; 260px muito_separado; 340px muito_separado
- StandHeavyPunch: 110px pegou; 180px pegou; 260px muito_separado; 340px muito_separado
- StandJoudanHeavy: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- StandJoudanLight: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- StandLightKick: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- StandLightPunch: 110px pegou; 180px pegou; 260px muito_separado; 340px muito_separado
- StandTatsumakiHeavy: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- StandTatsumakiLight: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- SuperThrowState: 110px pegou; 180px muito_separado; 260px muito_separado; 340px muito_separado

### Varredura de altura dos aereos a 150px

- AirDivekickHeavy: altura 140px pegou; altura 240px pegou; altura 340px pegou
- AirDivekickLight: altura 140px pegou; altura 240px pegou; altura 340px pegou
- AirHadoukenHeavy: altura 140px sem_ativacao; altura 240px sem_ativacao; altura 340px sem_ativacao
- AirHadoukenLight: altura 140px sem_ativacao; altura 240px sem_ativacao; altura 340px sem_ativacao
- AirHeavyKick: altura 140px pegou; altura 240px passou_por_baixo; altura 340px passou_por_baixo
- AirHeavyPunch: altura 140px pegou; altura 240px passou_por_baixo; altura 340px passou_por_baixo
- AirLightKick: altura 140px pegou; altura 240px pegou; altura 340px passou_por_baixo
- AirLightPunch: altura 140px passou_por_baixo; altura 240px passou_por_baixo; altura 340px passou_por_baixo
- AirTatsumakiHeavy: altura 140px pegou; altura 240px pegou; altura 340px pegou
- AirTatsumakiLight: altura 140px pegou; altura 240px pegou; altura 340px pegou

### Combo Trials executados

- Jab, jab, Hadouken (StandLightPunch -> StandLightPunch -> StandHadoukenLight) a 130px: combo — StandLightPunch pegou (frame 4, espacamento 130px, dano 42); StandLightPunch pegou (frame 11, espacamento 136px, dano 34) [cancel no frame +0, espacamento 130px]; StandHadoukenLight pegou (frame 38, espacamento 143px, dano 71) [cancel no frame +0, espacamento 136px]
- Jab, jab, Hadouken (StandLightPunch -> StandLightPunch -> StandHadoukenLight) a 190px: combo — StandLightPunch pegou (frame 4, espacamento 190px, dano 42); StandLightPunch pegou (frame 11, espacamento 196px, dano 34) [cancel no frame +0, espacamento 190px]; StandHadoukenLight pegou (frame 38, espacamento 203px, dano 71) [cancel no frame +0, espacamento 196px]
- Confirmacao pro Shoryuken (StandLightPunch -> StandHeavyPunch -> ShoryukenLight) a 130px: combo — StandLightPunch pegou (frame 4, espacamento 130px, dano 42); StandHeavyPunch pegou (frame 11, espacamento 136px, dano 68) [cancel no frame +0, espacamento 130px]; ShoryukenLight pegou (frame 37, espacamento 110px, dano 99) [cancel no frame +0, espacamento 136px]
- Confirmacao pro Shoryuken (StandLightPunch -> StandHeavyPunch -> ShoryukenLight) a 190px: combo — StandLightPunch pegou (frame 4, espacamento 190px, dano 42); StandHeavyPunch pegou (frame 11, espacamento 196px, dano 68) [cancel no frame +0, espacamento 190px]; ShoryukenLight pegou (frame 30, espacamento 135px, dano 99) [cancel no frame +0, espacamento 196px]
- Chutes pro Tatsumaki (StandLightKick -> StandHeavyKick -> StandTatsumakiLight) a 130px: combo — StandLightKick pegou (frame 4, espacamento 130px, dano 47); StandHeavyKick pegou (frame 11, espacamento 123px, dano 71) [cancel no frame +0, espacamento 130px]; StandTatsumakiLight pegou (frame 11, espacamento 110px, dano 54) [cancel no frame +0, espacamento 123px]
- Chutes pro Tatsumaki (StandLightKick -> StandHeavyKick -> StandTatsumakiLight) a 190px: combo — StandLightKick pegou (frame 4, espacamento 190px, dano 47); StandHeavyKick pegou (frame 11, espacamento 197px, dano 71) [cancel no frame +0, espacamento 190px]; StandTatsumakiLight pegou (frame 11, espacamento 177px, dano 54) [cancel no frame +0, espacamento 197px]

### Amostra contra defensor bloqueando em pe

- StandLightPunch a 150px: StandLightPunch bloqueado (frame 4, espacamento 154px)
- StandHeavyPunch a 150px: StandHeavyPunch bloqueado (frame 4, espacamento 154px)
- CrouchLightKick a 150px: CrouchLightKick pegou (frame 4, espacamento 154px, dano 42)
- StandHadoukenLight a 150px: StandHadoukenLight bloqueado (frame 32, espacamento 238px)

## zoner atacando balanced

Rotas executaveis de hit profundidade 2 a 150px (aereas a 220px de altura): 198 rotas, 172 combos de verdade, 2 conectaram sem ser combo (defensor ja livre), 24 quebraram.

### Rotas que pegam (combo de verdade)

- AirHeavyKick -> AirDivekickHeavy: AirHeavyKick pegou (frame 11, espacamento 150px, dano 95); AirDivekickHeavy pegou (frame 11, espacamento 128px, dano 89) [cancel no frame +0, espacamento 150px]
- AirHeavyKick -> AirDivekickLight: AirHeavyKick pegou (frame 11, espacamento 150px, dano 95); AirDivekickLight pegou (frame 11, espacamento 138px, dano 64) [cancel no frame +0, espacamento 150px]
- AirHeavyKick -> AirTatsumakiHeavy: AirHeavyKick pegou (frame 11, espacamento 150px, dano 95); AirTatsumakiHeavy pegou (frame 11, espacamento 134px, dano 106) [cancel no frame +0, espacamento 150px]
- AirHeavyKick -> AirTatsumakiLight: AirHeavyKick pegou (frame 11, espacamento 150px, dano 95); AirTatsumakiLight pegou (frame 11, espacamento 143px, dano 76) [cancel no frame +0, espacamento 150px]
- AirLightKick -> AirDivekickHeavy: AirLightKick pegou (frame 12, espacamento 150px, dano 58); AirDivekickHeavy pegou (frame 11, espacamento 124px, dano 89) [cancel no frame +0, espacamento 150px]
- AirLightKick -> AirDivekickLight: AirLightKick pegou (frame 12, espacamento 150px, dano 58); AirDivekickLight pegou (frame 11, espacamento 134px, dano 64) [cancel no frame +0, espacamento 150px]
- AirLightKick -> AirHeavyKick: AirLightKick pegou (frame 12, espacamento 150px, dano 58); AirHeavyKick pegou (frame 11, espacamento 157px, dano 76) [cancel no frame +0, espacamento 150px]
- AirLightKick -> AirHeavyPunch: AirLightKick pegou (frame 12, espacamento 150px, dano 58); AirHeavyPunch pegou (frame 14, espacamento 159px, dano 76) [cancel no frame +0, espacamento 150px]
- AirLightKick -> AirLightPunch: AirLightKick pegou (frame 12, espacamento 150px, dano 58); AirLightPunch pegou (frame 11, espacamento 157px, dano 47) [cancel no frame +0, espacamento 150px]
- AirLightKick -> AirTatsumakiHeavy: AirLightKick pegou (frame 12, espacamento 150px, dano 58); AirTatsumakiHeavy pegou (frame 11, espacamento 129px, dano 106) [cancel no frame +0, espacamento 150px]
- AirLightKick -> AirTatsumakiLight: AirLightKick pegou (frame 12, espacamento 150px, dano 58); AirTatsumakiLight pegou (frame 11, espacamento 138px, dano 76) [cancel no frame +0, espacamento 150px]
- AirLightPunch -> AirDivekickHeavy: AirLightPunch pegou (frame 11, espacamento 150px, dano 58); AirDivekickHeavy pegou (frame 11, espacamento 124px, dano 89) [cancel no frame +0, espacamento 150px]
- AirLightPunch -> AirDivekickLight: AirLightPunch pegou (frame 11, espacamento 150px, dano 58); AirDivekickLight pegou (frame 11, espacamento 134px, dano 64) [cancel no frame +0, espacamento 150px]
- AirLightPunch -> AirHeavyKick: AirLightPunch pegou (frame 11, espacamento 150px, dano 58); AirHeavyKick pegou (frame 11, espacamento 157px, dano 76) [cancel no frame +0, espacamento 150px]
- AirLightPunch -> AirHeavyPunch: AirLightPunch pegou (frame 11, espacamento 150px, dano 58); AirHeavyPunch pegou (frame 15, espacamento 159px, dano 76) [cancel no frame +0, espacamento 150px]
- AirLightPunch -> AirLightKick: AirLightPunch pegou (frame 11, espacamento 150px, dano 58); AirLightKick pegou (frame 11, espacamento 157px, dano 47) [cancel no frame +0, espacamento 150px]
- AirLightPunch -> AirTatsumakiHeavy: AirLightPunch pegou (frame 11, espacamento 150px, dano 58); AirTatsumakiHeavy pegou (frame 11, espacamento 129px, dano 106) [cancel no frame +0, espacamento 150px]
- AirLightPunch -> AirTatsumakiLight: AirLightPunch pegou (frame 11, espacamento 150px, dano 58); AirTatsumakiLight pegou (frame 11, espacamento 138px, dano 76) [cancel no frame +0, espacamento 150px]
- CrouchHadoukenHeavy -> SuperThrowState: CrouchHadoukenHeavy pegou (frame 32, espacamento 150px, dano 106); SuperThrowState pegou (frame 9, espacamento 141px, dano 180) [cancel no frame +0, espacamento 150px]
- CrouchHadoukenLight -> SuperThrowState: CrouchHadoukenLight pegou (frame 32, espacamento 150px, dano 69); SuperThrowState pegou (frame 10, espacamento 142px, dano 180) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> CrouchHadoukenHeavy: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 95); CrouchHadoukenHeavy pegou (frame 38, espacamento 110px, dano 106) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> CrouchHadoukenLight: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 95); CrouchHadoukenLight pegou (frame 38, espacamento 110px, dano 69) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> CrouchTatsumakiHeavy: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 95); CrouchTatsumakiHeavy pegou (frame 11, espacamento 110px, dano 106) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> CrouchTatsumakiLight: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 95); CrouchTatsumakiLight pegou (frame 11, espacamento 110px, dano 76) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> HybridDashState: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 95); HybridDashState pegou (frame 11, espacamento 110px, dano 59) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> NormalThrowState: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 95); NormalThrowState pegou (frame 11, espacamento 137px, dano 120) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> ShoryukenHeavy: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 95); ShoryukenHeavy pegou (frame 45, espacamento 110px, dano 138) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> ShoryukenLight: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 95); ShoryukenLight pegou (frame 35, espacamento 110px, dano 101) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> StandHadoukenHeavy: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 95); StandHadoukenHeavy pegou (frame 38, espacamento 110px, dano 106) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> StandHadoukenLight: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 95); StandHadoukenLight pegou (frame 38, espacamento 110px, dano 69) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> StandJoudanHeavy: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 95); StandJoudanHeavy pegou (frame 11, espacamento 110px, dano 110) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> StandJoudanLight: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 95); StandJoudanLight pegou (frame 11, espacamento 110px, dano 81) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> StandTatsumakiHeavy: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 95); StandTatsumakiHeavy pegou (frame 11, espacamento 110px, dano 106) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> StandTatsumakiLight: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 95); StandTatsumakiLight pegou (frame 11, espacamento 110px, dano 76) [cancel no frame +0, espacamento 150px]
- CrouchHeavyKick -> SuperThrowState: CrouchHeavyKick pegou (frame 4, espacamento 150px, dano 95); SuperThrowState pegou (frame 11, espacamento 137px, dano 180) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> CrouchHadoukenHeavy: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 101); CrouchHadoukenHeavy pegou (frame 38, espacamento 190px, dano 85) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> CrouchHadoukenLight: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 101); CrouchHadoukenLight pegou (frame 38, espacamento 190px, dano 55) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> CrouchTatsumakiHeavy: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 101); CrouchTatsumakiHeavy pegou (frame 11, espacamento 117px, dano 106) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> CrouchTatsumakiLight: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 101); CrouchTatsumakiLight pegou (frame 11, espacamento 126px, dano 76) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> HybridDashState: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 101); HybridDashState pegou (frame 11, espacamento 127px, dano 59) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> ShoryukenHeavy: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 101); ShoryukenHeavy pegou (frame 36, espacamento 111px, dano 110) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> ShoryukenLight: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 101); ShoryukenLight pegou (frame 30, espacamento 112px, dano 81) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> StandHadoukenHeavy: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 101); StandHadoukenHeavy pegou (frame 38, espacamento 190px, dano 85) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> StandHadoukenLight: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 101); StandHadoukenLight pegou (frame 38, espacamento 190px, dano 55) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> StandJoudanHeavy: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 101); StandJoudanHeavy pegou (frame 11, espacamento 117px, dano 110) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> StandJoudanLight: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 101); StandJoudanLight pegou (frame 11, espacamento 117px, dano 81) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> StandTatsumakiHeavy: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 101); StandTatsumakiHeavy pegou (frame 11, espacamento 117px, dano 106) [cancel no frame +0, espacamento 150px]
- CrouchHeavyPunch -> StandTatsumakiLight: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 101); StandTatsumakiLight pegou (frame 11, espacamento 126px, dano 76) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> CrouchHadoukenHeavy: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); CrouchHadoukenHeavy pegou (frame 38, espacamento 142px, dano 106) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> CrouchHadoukenLight: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); CrouchHadoukenLight pegou (frame 38, espacamento 142px, dano 69) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> CrouchHeavyKick: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); CrouchHeavyKick pegou (frame 11, espacamento 144px, dano 76) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> CrouchHeavyPunch: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); CrouchHeavyPunch pegou (frame 11, espacamento 144px, dano 81) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> CrouchLightPunch: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); CrouchLightPunch pegou (frame 11, espacamento 144px, dano 34) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> CrouchTatsumakiHeavy: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); CrouchTatsumakiHeavy pegou (frame 11, espacamento 110px, dano 106) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> CrouchTatsumakiLight: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); CrouchTatsumakiLight pegou (frame 11, espacamento 110px, dano 76) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> HybridDashState: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); HybridDashState pegou (frame 11, espacamento 111px, dano 59) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> NormalThrowState: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); NormalThrowState pegou (frame 16, espacamento 142px, dano 120) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> ShoryukenHeavy: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); ShoryukenHeavy pegou (frame 52, espacamento 110px, dano 138) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> ShoryukenLight: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); ShoryukenLight pegou (frame 41, espacamento 110px, dano 101) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> StandHadoukenHeavy: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); StandHadoukenHeavy pegou (frame 38, espacamento 142px, dano 106) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> StandHadoukenLight: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); StandHadoukenLight pegou (frame 38, espacamento 142px, dano 69) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> StandHeavyKick: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); StandHeavyKick pegou (frame 11, espacamento 144px, dano 81) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> StandHeavyPunch: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); StandHeavyPunch pegou (frame 11, espacamento 144px, dano 76) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> StandJoudanHeavy: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); StandJoudanHeavy pegou (frame 11, espacamento 110px, dano 110) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> StandJoudanLight: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); StandJoudanLight pegou (frame 11, espacamento 110px, dano 81) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> StandLightKick: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); StandLightKick pegou (frame 11, espacamento 144px, dano 42) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> StandLightPunch: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); StandLightPunch pegou (frame 11, espacamento 144px, dano 38) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> StandTatsumakiHeavy: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); StandTatsumakiHeavy pegou (frame 11, espacamento 110px, dano 106) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> StandTatsumakiLight: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); StandTatsumakiLight pegou (frame 11, espacamento 110px, dano 76) [cancel no frame +0, espacamento 150px]
- CrouchLightKick -> SuperThrowState: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); SuperThrowState pegou (frame 16, espacamento 142px, dano 180) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> CrouchHadoukenHeavy: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); CrouchHadoukenHeavy pegou (frame 38, espacamento 156px, dano 106) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> CrouchHadoukenLight: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); CrouchHadoukenLight pegou (frame 38, espacamento 156px, dano 69) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> CrouchHeavyKick: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); CrouchHeavyKick pegou (frame 11, espacamento 155px, dano 76) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> CrouchHeavyPunch: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); CrouchHeavyPunch pegou (frame 11, espacamento 155px, dano 81) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> CrouchLightKick: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); CrouchLightKick pegou (frame 11, espacamento 155px, dano 38) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> CrouchLightPunch: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); CrouchLightPunch pegou (frame 11, espacamento 155px, dano 34) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> CrouchTatsumakiHeavy: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); CrouchTatsumakiHeavy pegou (frame 11, espacamento 112px, dano 106) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> CrouchTatsumakiLight: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); CrouchTatsumakiLight pegou (frame 11, espacamento 120px, dano 76) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> HybridDashState: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); HybridDashState pegou (frame 11, espacamento 122px, dano 59) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> ShoryukenHeavy: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); ShoryukenHeavy pegou (frame 49, espacamento 110px, dano 138) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> ShoryukenLight: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); ShoryukenLight pegou (frame 38, espacamento 110px, dano 101) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> StandHadoukenHeavy: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); StandHadoukenHeavy pegou (frame 38, espacamento 156px, dano 106) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> StandHadoukenLight: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); StandHadoukenLight pegou (frame 38, espacamento 156px, dano 69) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> StandHeavyKick: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); StandHeavyKick pegou (frame 11, espacamento 155px, dano 81) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> StandHeavyPunch: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); StandHeavyPunch pegou (frame 11, espacamento 155px, dano 76) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> StandJoudanHeavy: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); StandJoudanHeavy pegou (frame 11, espacamento 112px, dano 110) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> StandJoudanLight: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); StandJoudanLight pegou (frame 11, espacamento 112px, dano 81) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> StandLightKick: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); StandLightKick pegou (frame 11, espacamento 155px, dano 42) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> StandLightPunch: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); StandLightPunch pegou (frame 11, espacamento 155px, dano 38) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> StandTatsumakiHeavy: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); StandTatsumakiHeavy pegou (frame 11, espacamento 112px, dano 106) [cancel no frame +0, espacamento 150px]
- CrouchLightPunch -> StandTatsumakiLight: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); StandTatsumakiLight pegou (frame 11, espacamento 120px, dano 76) [cancel no frame +0, espacamento 150px]
- CrouchTatsumakiHeavy -> SuperThrowState: CrouchTatsumakiHeavy pegou (frame 4, espacamento 110px, dano 132); SuperThrowState pegou (frame 11, espacamento 134px, dano 180) [cancel no frame +0, espacamento 110px]
- CrouchTatsumakiLight -> SuperThrowState: CrouchTatsumakiLight pegou (frame 4, espacamento 115px, dano 95); SuperThrowState pegou (frame 11, espacamento 135px, dano 180) [cancel no frame +0, espacamento 115px]
- HybridDashState -> SuperThrowState: HybridDashState pegou (frame 4, espacamento 117px, dano 74); SuperThrowState pegou (frame 11, espacamento 133px, dano 180) [cancel no frame +0, espacamento 117px]
- ShoryukenHeavy -> SuperThrowState: ShoryukenHeavy pegou (frame 43, espacamento 110px, dano 138); SuperThrowState pegou (frame 11, espacamento 124px, dano 180) [cancel no frame +0, espacamento 110px]
- ShoryukenLight -> SuperThrowState: ShoryukenLight pegou (frame 32, espacamento 110px, dano 101); SuperThrowState pegou (frame 11, espacamento 120px, dano 180) [cancel no frame +0, espacamento 110px]
- StandHadoukenHeavy -> SuperThrowState: StandHadoukenHeavy pegou (frame 32, espacamento 150px, dano 106); SuperThrowState pegou (frame 9, espacamento 141px, dano 180) [cancel no frame +0, espacamento 150px]
- StandHadoukenLight -> SuperThrowState: StandHadoukenLight pegou (frame 32, espacamento 150px, dano 69); SuperThrowState pegou (frame 10, espacamento 142px, dano 180) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> CrouchHadoukenHeavy: StandHeavyKick pegou (frame 4, espacamento 150px, dano 101); CrouchHadoukenHeavy pegou (frame 38, espacamento 122px, dano 106) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> CrouchHadoukenLight: StandHeavyKick pegou (frame 4, espacamento 150px, dano 101); CrouchHadoukenLight pegou (frame 38, espacamento 122px, dano 69) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> CrouchTatsumakiHeavy: StandHeavyKick pegou (frame 4, espacamento 150px, dano 101); CrouchTatsumakiHeavy pegou (frame 11, espacamento 110px, dano 106) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> CrouchTatsumakiLight: StandHeavyKick pegou (frame 4, espacamento 150px, dano 101); CrouchTatsumakiLight pegou (frame 11, espacamento 110px, dano 76) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> HybridDashState: StandHeavyKick pegou (frame 4, espacamento 150px, dano 101); HybridDashState pegou (frame 11, espacamento 110px, dano 59) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> NormalThrowState: StandHeavyKick pegou (frame 4, espacamento 150px, dano 101); NormalThrowState pegou (frame 11, espacamento 135px, dano 120) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> ShoryukenHeavy: StandHeavyKick pegou (frame 4, espacamento 150px, dano 101); ShoryukenHeavy pegou (frame 56, espacamento 110px, dano 138) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> ShoryukenLight: StandHeavyKick pegou (frame 4, espacamento 150px, dano 101); ShoryukenLight pegou (frame 46, espacamento 110px, dano 101) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> StandHadoukenHeavy: StandHeavyKick pegou (frame 4, espacamento 150px, dano 101); StandHadoukenHeavy pegou (frame 38, espacamento 122px, dano 106) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> StandHadoukenLight: StandHeavyKick pegou (frame 4, espacamento 150px, dano 101); StandHadoukenLight pegou (frame 38, espacamento 122px, dano 69) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> StandJoudanHeavy: StandHeavyKick pegou (frame 4, espacamento 150px, dano 101); StandJoudanHeavy pegou (frame 11, espacamento 110px, dano 110) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> StandJoudanLight: StandHeavyKick pegou (frame 4, espacamento 150px, dano 101); StandJoudanLight pegou (frame 11, espacamento 110px, dano 81) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> StandTatsumakiHeavy: StandHeavyKick pegou (frame 4, espacamento 150px, dano 101); StandTatsumakiHeavy pegou (frame 11, espacamento 110px, dano 106) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> StandTatsumakiLight: StandHeavyKick pegou (frame 4, espacamento 150px, dano 101); StandTatsumakiLight pegou (frame 11, espacamento 110px, dano 76) [cancel no frame +0, espacamento 150px]
- StandHeavyKick -> SuperThrowState: StandHeavyKick pegou (frame 4, espacamento 150px, dano 101); SuperThrowState pegou (frame 11, espacamento 135px, dano 180) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> CrouchHadoukenHeavy: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 95); CrouchHadoukenHeavy pegou (frame 38, espacamento 173px, dano 106) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> CrouchHadoukenLight: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 95); CrouchHadoukenLight pegou (frame 38, espacamento 173px, dano 69) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> CrouchTatsumakiHeavy: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 95); CrouchTatsumakiHeavy pegou (frame 11, espacamento 120px, dano 106) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> CrouchTatsumakiLight: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 95); CrouchTatsumakiLight pegou (frame 11, espacamento 128px, dano 76) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> HybridDashState: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 95); HybridDashState pegou (frame 11, espacamento 130px, dano 59) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> ShoryukenHeavy: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 95); ShoryukenHeavy pegou (frame 46, espacamento 110px, dano 138) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> ShoryukenLight: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 95); ShoryukenLight pegou (frame 34, espacamento 110px, dano 101) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> StandHadoukenHeavy: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 95); StandHadoukenHeavy pegou (frame 38, espacamento 173px, dano 106) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> StandHadoukenLight: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 95); StandHadoukenLight pegou (frame 38, espacamento 173px, dano 69) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> StandJoudanHeavy: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 95); StandJoudanHeavy pegou (frame 11, espacamento 120px, dano 110) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> StandJoudanLight: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 95); StandJoudanLight pegou (frame 11, espacamento 120px, dano 81) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> StandTatsumakiHeavy: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 95); StandTatsumakiHeavy pegou (frame 11, espacamento 120px, dano 106) [cancel no frame +0, espacamento 150px]
- StandHeavyPunch -> StandTatsumakiLight: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 95); StandTatsumakiLight pegou (frame 11, espacamento 128px, dano 76) [cancel no frame +0, espacamento 150px]
- StandJoudanLight -> SuperThrowState: StandJoudanLight pegou (frame 4, espacamento 110px, dano 101); SuperThrowState pegou (frame 11, espacamento 135px, dano 180) [cancel no frame +0, espacamento 110px]
- StandLightKick -> CrouchHadoukenHeavy: StandLightKick pegou (frame 4, espacamento 150px, dano 53); CrouchHadoukenHeavy pegou (frame 38, espacamento 141px, dano 106) [cancel no frame +0, espacamento 150px]
- StandLightKick -> CrouchHadoukenLight: StandLightKick pegou (frame 4, espacamento 150px, dano 53); CrouchHadoukenLight pegou (frame 38, espacamento 141px, dano 69) [cancel no frame +0, espacamento 150px]
- StandLightKick -> CrouchHeavyKick: StandLightKick pegou (frame 4, espacamento 150px, dano 53); CrouchHeavyKick pegou (frame 11, espacamento 143px, dano 76) [cancel no frame +0, espacamento 150px]
- StandLightKick -> CrouchHeavyPunch: StandLightKick pegou (frame 4, espacamento 150px, dano 53); CrouchHeavyPunch pegou (frame 11, espacamento 143px, dano 81) [cancel no frame +0, espacamento 150px]
- StandLightKick -> CrouchLightKick: StandLightKick pegou (frame 4, espacamento 150px, dano 53); CrouchLightKick pegou (frame 11, espacamento 143px, dano 38) [cancel no frame +0, espacamento 150px]
- StandLightKick -> CrouchLightPunch: StandLightKick pegou (frame 4, espacamento 150px, dano 53); CrouchLightPunch pegou (frame 11, espacamento 143px, dano 34) [cancel no frame +0, espacamento 150px]
- StandLightKick -> CrouchTatsumakiHeavy: StandLightKick pegou (frame 4, espacamento 150px, dano 53); CrouchTatsumakiHeavy pegou (frame 11, espacamento 110px, dano 106) [cancel no frame +0, espacamento 150px]
- StandLightKick -> CrouchTatsumakiLight: StandLightKick pegou (frame 4, espacamento 150px, dano 53); CrouchTatsumakiLight pegou (frame 11, espacamento 110px, dano 76) [cancel no frame +0, espacamento 150px]
- StandLightKick -> HybridDashState: StandLightKick pegou (frame 4, espacamento 150px, dano 53); HybridDashState pegou (frame 11, espacamento 110px, dano 59) [cancel no frame +0, espacamento 150px]
- StandLightKick -> NormalThrowState: StandLightKick pegou (frame 4, espacamento 150px, dano 53); NormalThrowState pegou (frame 13, espacamento 142px, dano 120) [cancel no frame +0, espacamento 150px]
- StandLightKick -> ShoryukenHeavy: StandLightKick pegou (frame 4, espacamento 150px, dano 53); ShoryukenHeavy pegou (frame 52, espacamento 110px, dano 138) [cancel no frame +0, espacamento 150px]
- StandLightKick -> ShoryukenLight: StandLightKick pegou (frame 4, espacamento 150px, dano 53); ShoryukenLight pegou (frame 42, espacamento 110px, dano 101) [cancel no frame +0, espacamento 150px]
- StandLightKick -> StandHadoukenHeavy: StandLightKick pegou (frame 4, espacamento 150px, dano 53); StandHadoukenHeavy pegou (frame 38, espacamento 141px, dano 106) [cancel no frame +0, espacamento 150px]
- StandLightKick -> StandHadoukenLight: StandLightKick pegou (frame 4, espacamento 150px, dano 53); StandHadoukenLight pegou (frame 38, espacamento 141px, dano 69) [cancel no frame +0, espacamento 150px]
- StandLightKick -> StandHeavyKick: StandLightKick pegou (frame 4, espacamento 150px, dano 53); StandHeavyKick pegou (frame 11, espacamento 143px, dano 81) [cancel no frame +0, espacamento 150px]
- StandLightKick -> StandHeavyPunch: StandLightKick pegou (frame 4, espacamento 150px, dano 53); StandHeavyPunch pegou (frame 11, espacamento 143px, dano 76) [cancel no frame +0, espacamento 150px]
- StandLightKick -> StandJoudanHeavy: StandLightKick pegou (frame 4, espacamento 150px, dano 53); StandJoudanHeavy pegou (frame 11, espacamento 110px, dano 110) [cancel no frame +0, espacamento 150px]
- StandLightKick -> StandJoudanLight: StandLightKick pegou (frame 4, espacamento 150px, dano 53); StandJoudanLight pegou (frame 11, espacamento 110px, dano 81) [cancel no frame +0, espacamento 150px]
- StandLightKick -> StandLightPunch: StandLightKick pegou (frame 4, espacamento 150px, dano 53); StandLightPunch pegou (frame 11, espacamento 143px, dano 38) [cancel no frame +0, espacamento 150px]
- StandLightKick -> StandTatsumakiHeavy: StandLightKick pegou (frame 4, espacamento 150px, dano 53); StandTatsumakiHeavy pegou (frame 11, espacamento 110px, dano 106) [cancel no frame +0, espacamento 150px]
- StandLightKick -> StandTatsumakiLight: StandLightKick pegou (frame 4, espacamento 150px, dano 53); StandTatsumakiLight pegou (frame 11, espacamento 110px, dano 76) [cancel no frame +0, espacamento 150px]
- StandLightKick -> SuperThrowState: StandLightKick pegou (frame 4, espacamento 150px, dano 53); SuperThrowState pegou (frame 13, espacamento 142px, dano 180) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> CrouchHadoukenHeavy: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); CrouchHadoukenHeavy pegou (frame 38, espacamento 158px, dano 106) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> CrouchHadoukenLight: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); CrouchHadoukenLight pegou (frame 38, espacamento 158px, dano 69) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> CrouchHeavyKick: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); CrouchHeavyKick pegou (frame 11, espacamento 156px, dano 76) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> CrouchHeavyPunch: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); CrouchHeavyPunch pegou (frame 11, espacamento 156px, dano 81) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> CrouchLightKick: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); CrouchLightKick pegou (frame 11, espacamento 156px, dano 38) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> CrouchLightPunch: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); CrouchLightPunch pegou (frame 11, espacamento 156px, dano 34) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> CrouchTatsumakiHeavy: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); CrouchTatsumakiHeavy pegou (frame 11, espacamento 112px, dano 106) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> CrouchTatsumakiLight: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); CrouchTatsumakiLight pegou (frame 11, espacamento 121px, dano 76) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> HybridDashState: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); HybridDashState pegou (frame 11, espacamento 122px, dano 59) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> ShoryukenHeavy: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); ShoryukenHeavy pegou (frame 49, espacamento 110px, dano 138) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> ShoryukenLight: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); ShoryukenLight pegou (frame 37, espacamento 110px, dano 101) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> StandHadoukenHeavy: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); StandHadoukenHeavy pegou (frame 38, espacamento 158px, dano 106) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> StandHadoukenLight: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); StandHadoukenLight pegou (frame 38, espacamento 158px, dano 69) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> StandHeavyKick: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); StandHeavyKick pegou (frame 11, espacamento 156px, dano 81) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> StandHeavyPunch: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); StandHeavyPunch pegou (frame 11, espacamento 156px, dano 76) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> StandJoudanHeavy: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); StandJoudanHeavy pegou (frame 11, espacamento 112px, dano 110) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> StandJoudanLight: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); StandJoudanLight pegou (frame 11, espacamento 112px, dano 81) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> StandLightKick: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); StandLightKick pegou (frame 11, espacamento 156px, dano 42) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> StandLightPunch: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); StandLightPunch pegou (frame 11, espacamento 156px, dano 38) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> StandTatsumakiHeavy: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); StandTatsumakiHeavy pegou (frame 11, espacamento 112px, dano 106) [cancel no frame +0, espacamento 150px]
- StandLightPunch -> StandTatsumakiLight: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); StandTatsumakiLight pegou (frame 11, espacamento 121px, dano 76) [cancel no frame +0, espacamento 150px]
- StandTatsumakiHeavy -> SuperThrowState: StandTatsumakiHeavy pegou (frame 4, espacamento 110px, dano 132); SuperThrowState pegou (frame 11, espacamento 134px, dano 180) [cancel no frame +0, espacamento 110px]
- StandTatsumakiLight -> SuperThrowState: StandTatsumakiLight pegou (frame 4, espacamento 115px, dano 95); SuperThrowState pegou (frame 11, espacamento 135px, dano 180) [cancel no frame +0, espacamento 115px]

### Rotas que conectam mas nao sao combo

- CrouchLightKick -> CrouchLightKick: CrouchLightKick pegou (frame 4, espacamento 150px, dano 48); CrouchLightKick pegou (frame 4, espacamento 142px, dano 48) [link no frame +33, espacamento 142px] defensor ja livre
- StandLightKick -> StandLightKick: StandLightKick pegou (frame 4, espacamento 150px, dano 53); StandLightKick pegou (frame 4, espacamento 141px, dano 53) [link no frame +45, espacamento 141px] defensor ja livre

### Rotas que quebram (diagnostico)

- AirHeavyKick -> AirHadoukenHeavy: AirHeavyKick pegou (frame 11, espacamento 150px, dano 95); AirHadoukenHeavy whiff: sem_ativacao (golpe terminou/pousou antes de ativar; espacamento final 170px)
- AirHeavyKick -> AirHadoukenLight: AirHeavyKick pegou (frame 11, espacamento 150px, dano 95); AirHadoukenLight whiff: sem_ativacao (golpe terminou/pousou antes de ativar; espacamento final 170px)
- AirHeavyPunch -> AirDivekickHeavy: AirHeavyPunch whiff: passou_por_baixo (hitbox passou 109px por cima da hurtbox; espacamento final 150px)
- AirHeavyPunch -> AirDivekickLight: AirHeavyPunch whiff: passou_por_baixo (hitbox passou 109px por cima da hurtbox; espacamento final 150px)
- AirHeavyPunch -> AirHadoukenHeavy: AirHeavyPunch whiff: passou_por_baixo (hitbox passou 109px por cima da hurtbox; espacamento final 150px)
- AirHeavyPunch -> AirHadoukenLight: AirHeavyPunch whiff: passou_por_baixo (hitbox passou 109px por cima da hurtbox; espacamento final 150px)
- AirHeavyPunch -> AirTatsumakiHeavy: AirHeavyPunch whiff: passou_por_baixo (hitbox passou 109px por cima da hurtbox; espacamento final 150px)
- AirHeavyPunch -> AirTatsumakiLight: AirHeavyPunch whiff: passou_por_baixo (hitbox passou 109px por cima da hurtbox; espacamento final 150px)
- AirLightKick -> AirHadoukenHeavy: AirLightKick pegou (frame 12, espacamento 150px, dano 58); AirHadoukenHeavy whiff: sem_ativacao (golpe terminou/pousou antes de ativar; espacamento final 160px)
- AirLightKick -> AirHadoukenLight: AirLightKick pegou (frame 12, espacamento 150px, dano 58); AirHadoukenLight whiff: sem_ativacao (golpe terminou/pousou antes de ativar; espacamento final 160px)
- AirLightKick -> AirLightKick: AirLightKick pegou (frame 12, espacamento 150px, dano 58); AirLightKick whiff: sem_ativacao (golpe terminou/pousou antes de ativar; espacamento final 160px)
- AirLightPunch -> AirHadoukenHeavy: AirLightPunch pegou (frame 11, espacamento 150px, dano 58); AirHadoukenHeavy whiff: sem_ativacao (golpe terminou/pousou antes de ativar; espacamento final 160px)
- AirLightPunch -> AirHadoukenLight: AirLightPunch pegou (frame 11, espacamento 150px, dano 58); AirHadoukenLight whiff: sem_ativacao (golpe terminou/pousou antes de ativar; espacamento final 160px)
- AirLightPunch -> AirLightPunch: AirLightPunch pegou (frame 11, espacamento 150px, dano 58); AirLightPunch whiff: sem_ativacao (golpe terminou/pousou antes de ativar; espacamento final 160px)
- CrouchHeavyPunch -> NormalThrowState: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 101); NormalThrowState whiff: muito_separado (faltaram 16px pra hitbox encostar; espacamento final 190px)
- CrouchHeavyPunch -> SuperThrowState: CrouchHeavyPunch pegou (frame 4, espacamento 150px, dano 101); SuperThrowState whiff: muito_separado (faltaram 16px pra hitbox encostar; espacamento final 190px)
- CrouchLightPunch -> NormalThrowState: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); NormalThrowState whiff: muito_separado (faltaram 12px pra hitbox encostar; espacamento final 156px)
- CrouchLightPunch -> SuperThrowState: CrouchLightPunch pegou (frame 4, espacamento 150px, dano 42); SuperThrowState whiff: muito_separado (faltaram 12px pra hitbox encostar; espacamento final 156px)
- NormalThrowState -> SuperThrowState: NormalThrowState whiff: muito_separado (faltaram 8px pra hitbox encostar; espacamento final 150px)
- StandHeavyPunch -> NormalThrowState: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 95); NormalThrowState whiff: muito_separado (faltaram 18px pra hitbox encostar; espacamento final 173px)
- StandHeavyPunch -> SuperThrowState: StandHeavyPunch pegou (frame 4, espacamento 150px, dano 95); SuperThrowState whiff: muito_separado (faltaram 18px pra hitbox encostar; espacamento final 173px)
- StandJoudanHeavy -> SuperThrowState: StandJoudanHeavy pegou (frame 4, espacamento 110px, dano 138); SuperThrowState whiff: sobreposicao_sem_contato (caixas sobrepuseram sem contato (regra de contato barrou); espacamento final 224px)
- StandLightPunch -> NormalThrowState: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); NormalThrowState whiff: muito_separado (faltaram 12px pra hitbox encostar; espacamento final 158px)
- StandLightPunch -> SuperThrowState: StandLightPunch pegou (frame 4, espacamento 150px, dano 48); SuperThrowState whiff: muito_separado (faltaram 12px pra hitbox encostar; espacamento final 158px)

### Varredura de distancia do golpe de abertura

Distancia inicial entre origens; pegou = contato limpo no defensor parado.

- CrouchHadoukenHeavy: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- CrouchHadoukenLight: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- CrouchHeavyKick: 110px pegou; 180px pegou; 260px pegou; 340px muito_separado
- CrouchHeavyPunch: 110px pegou; 180px pegou; 260px muito_separado; 340px muito_separado
- CrouchLightKick: 110px pegou; 180px pegou; 260px pegou; 340px muito_separado
- CrouchLightPunch: 110px pegou; 180px pegou; 260px pegou; 340px muito_separado
- CrouchTatsumakiHeavy: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- CrouchTatsumakiLight: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- HybridDashState: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- NormalThrowState: 110px pegou; 180px muito_separado; 260px muito_separado; 340px muito_separado
- ShoryukenHeavy: 110px pegou; 180px pegou; 260px pegou; 340px muito_separado
- ShoryukenLight: 110px pegou; 180px pegou; 260px pegou; 340px muito_separado
- StandHadoukenHeavy: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- StandHadoukenLight: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- StandHeavyKick: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- StandHeavyPunch: 110px pegou; 180px pegou; 260px muito_separado; 340px muito_separado
- StandJoudanHeavy: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- StandJoudanLight: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- StandLightKick: 110px pegou; 180px pegou; 260px pegou; 340px muito_separado
- StandLightPunch: 110px pegou; 180px pegou; 260px muito_separado; 340px muito_separado
- StandTatsumakiHeavy: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- StandTatsumakiLight: 110px pegou; 180px pegou; 260px pegou; 340px pegou
- SuperThrowState: 110px pegou; 180px muito_separado; 260px muito_separado; 340px muito_separado

### Varredura de altura dos aereos a 150px

- AirDivekickHeavy: altura 140px pegou; altura 240px pegou; altura 340px pegou
- AirDivekickLight: altura 140px pegou; altura 240px pegou; altura 340px pegou
- AirHadoukenHeavy: altura 140px sem_ativacao; altura 240px sem_ativacao; altura 340px sem_ativacao
- AirHadoukenLight: altura 140px sem_ativacao; altura 240px sem_ativacao; altura 340px sem_ativacao
- AirHeavyKick: altura 140px pegou; altura 240px pegou; altura 340px passou_por_baixo
- AirHeavyPunch: altura 140px passou_por_baixo; altura 240px passou_por_baixo; altura 340px passou_por_baixo
- AirLightKick: altura 140px pegou; altura 240px pegou; altura 340px passou_por_baixo
- AirLightPunch: altura 140px pegou; altura 240px pegou; altura 340px passou_por_baixo
- AirTatsumakiHeavy: altura 140px pegou; altura 240px pegou; altura 340px pegou
- AirTatsumakiLight: altura 140px pegou; altura 240px pegou; altura 340px pegou

### Combo Trials executados

- Normal pro Blast (StandLightPunch -> StandHadoukenLight) a 130px: combo — StandLightPunch pegou (frame 4, espacamento 130px, dano 48); StandHadoukenLight pegou (frame 38, espacamento 138px, dano 69) [cancel no frame +0, espacamento 130px]
- Normal pro Blast (StandLightPunch -> StandHadoukenLight) a 190px: combo — StandLightPunch pegou (frame 4, espacamento 190px, dano 48); StandHadoukenLight pegou (frame 38, espacamento 198px, dano 69) [cancel no frame +0, espacamento 190px]
- Confirmacao pro Blast pesado (StandLightPunch -> StandHeavyPunch -> StandHadoukenHeavy) a 130px: combo — StandLightPunch pegou (frame 4, espacamento 130px, dano 48); StandHeavyPunch pegou (frame 11, espacamento 136px, dano 76) [cancel no frame +0, espacamento 130px]; StandHadoukenHeavy pegou (frame 38, espacamento 159px, dano 106) [cancel no frame +0, espacamento 136px]
- Confirmacao pro Blast pesado (StandLightPunch -> StandHeavyPunch -> StandHadoukenHeavy) a 190px: combo — StandLightPunch pegou (frame 4, espacamento 190px, dano 48); StandHeavyPunch pegou (frame 11, espacamento 196px, dano 76) [cancel no frame +0, espacamento 190px]; StandHadoukenHeavy pegou (frame 38, espacamento 219px, dano 106) [cancel no frame +0, espacamento 196px]
- Chute pro Flash (CrouchLightKick -> ShoryukenLight) a 130px: combo — CrouchLightKick pegou (frame 4, espacamento 130px, dano 48); ShoryukenLight pegou (frame 46, espacamento 110px, dano 101) [cancel no frame +0, espacamento 130px]
- Chute pro Flash (CrouchLightKick -> ShoryukenLight) a 190px: combo — CrouchLightKick pegou (frame 4, espacamento 190px, dano 48); ShoryukenLight pegou (frame 30, espacamento 114px, dano 101) [cancel no frame +0, espacamento 190px]

### Amostra contra defensor bloqueando em pe

- StandLightPunch a 150px: StandLightPunch bloqueado (frame 4, espacamento 154px)
- StandHeavyPunch a 150px: StandHeavyPunch bloqueado (frame 4, espacamento 154px)
- CrouchLightKick a 150px: CrouchLightKick pegou (frame 4, espacamento 154px, dano 48)
- StandHadoukenLight a 150px: StandHadoukenLight bloqueado (frame 32, espacamento 238px)

