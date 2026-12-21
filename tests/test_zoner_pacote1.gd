extends SceneTree
# Pacote 1 de ajuste do Zoner (aprovado pelo Everton em 2026-12-16,
# aplicado depois dos pacotes 2 e 3): so ritmo do blast.
# Leve: recovery 0.22s -> 0.26s (o documento partia de 0.18 -> 0.26;
# o pacote 2 ja tinha levado a 0.22) e velocidade 520 -> 480.
# Pesado: recovery 0.28s -> 0.36s e velocidade 720 -> 680.
# Dano (leve 65, pesado 100), counter 1.25x, triangulo, hadouken do
# Balanced, chip, IA e comandos intactos.
# godot --headless --fixed-fps 60 --path . --script res://tests/test_zoner_pacote1.gd

var falhas := 0
var total := 0

func check(cond: bool, nome: String) -> void:
	total += 1
	print(("[OK] " if cond else "[FALHA] ") + nome)
	if not cond: falhas += 1

func _init() -> void:
	var leve = load("res://data/moves/zoner_blast_light.tres")
	var pesado = load("res://data/moves/zoner_blast_heavy.tres")
	check(leve != null and leve.recovery_frames == 16,
		"blast leve recovery 16f (0.26s do pacote 1, etapa 2)")
	check(leve != null and leve.proj_speed == 480.0,
		"blast leve velocidade 480 (pacote 1)")
	check(leve != null and leve.proj_damage == 65,
		"blast leve dano intacto (65, pacote 2)")
	check(pesado != null and pesado.recovery_frames == 22,
		"blast pesado recovery 22f (0.36s do pacote 1, etapa 2)")
	check(pesado != null and pesado.proj_speed == 680.0,
		"blast pesado velocidade 680 (pacote 1)")
	check(pesado != null and pesado.proj_damage == 100,
		"blast pesado dano intacto (100)")

	var zoner = load("res://data/characters/zoner.tres")
	check(zoner != null and absf(zoner.counter_hit_multiplier - 1.25) < 0.001,
		"counter-hit intacto (1.25x, pacote 3)")
	var cd = load("res://data/characters/CharacterData.gd")
	check(cd != null and absf(cd.TRIANGLE_WEIGHT - 0.35) < 0.001,
		"peso do triangulo intacto (0.35, pacote 3)")

	# Ritmo novo ainda e mais rapido que o hadouken do Balanced no
	# pesado e comparavel no leve: trava a relacao documentada.
	var had = load("res://data/moves/stand_hadouken_light.tres")
	check(had != null and leve.recovery_frames >= had.recovery_frames,
		"blast leve nao recupera antes do hadouken leve do Balanced")

	print("TESTE ZONER PACOTE 1: %d checagens, %d falhas" % [total, falhas])
	quit(1 if falhas > 0 else 0)
