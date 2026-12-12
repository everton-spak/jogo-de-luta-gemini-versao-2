class_name ComboTrialData
extends Resource

# Um Combo Trial do modo treino (F9). Um .tres por trial nesta pasta:
# editar a sequencia = editar o .tres, sem tocar em codigo.
# steps guarda os NOMES dos estados de ataque (leaf da FSM) na ordem em
# que precisam conectar (hit-confirm); step_labels e o texto do checklist
# exibido no HUD, na mesma ordem.

@export var character_id: String = "balanced"
@export var title: String = ""
@export var steps: PackedStringArray = []
@export var step_labels: PackedStringArray = []
# Tempo maximo entre um passo e o proximo antes da tentativa reiniciar.
@export var timeout_sec: float = 4.0

func is_valid() -> bool:
	return steps.size() > 0 and steps.size() == step_labels.size()
