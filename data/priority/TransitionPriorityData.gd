class_name TransitionPriorityData
extends Resource

# Prioridade de transicao declarada em dados (ideia do SunForce,
# aprovada em 2026-12-22; reimplementada, sem copiar codigo/assets
# dele, que nao tem licenca).
#
# Antes, quem vencia um empate dependia da ordem dos filhos na cena:
# a avaliacao da MoveList (InputBuffer) seguia a ordem da cena com
# JumpMove/ZonerFlashMove forcados pra frente no codigo, e o roteador
# dimensional (StateMachine) desempatava score igual pelo primeiro
# filho registrado. Reordenar a cena mudava a prioridade em silencio.
#
# Agora a ordem mora neste dado (transition_priority.tres), reproduzindo
# exatamente a ordem efetiva anterior:
#   move_order  = ordem de avaliacao dos moves (primeiro que casa vence;
#                 623/ShoryukenMove antes de 236/HadoukenMove).
#   state_order = ordem de desempate dos estados da FSM quando dois
#                 filhos tem o mesmo score dimensional (o primeiro da
#                 lista vence; so importa entre irmaos).
# Adicionar move/estado novo = declarar o nome aqui, na posicao
# desejada. tools/validate_priority.gd acusa nome faltando, duplicado
# ou desconhecido antes de jogar.

@export var move_order: PackedStringArray = []
@export var state_order: PackedStringArray = []

# Posicao declarada do nome (menor = maior prioridade); -1 se ausente.
static func rank_in(order: PackedStringArray, node_name: String) -> int:
	for i in order.size():
		if order[i] == node_name:
			return i
	return -1

# Ordena nos pela prioridade declarada. Nome nao declarado vai pro fim
# mantendo a ordem de entrada entre os nao declarados (fallback pra nao
# travar o jogo; o validador aponta a falta como erro).
static func ordered_nodes(nodes: Array, order: PackedStringArray) -> Array:
	var indexed: Array = []
	for i in nodes.size():
		var rank := rank_in(order, String(nodes[i].name))
		indexed.append({
			"node": nodes[i],
			"rank": rank if rank >= 0 else 100000 + i,
			"index": i,
		})
	indexed.sort_custom(func(a, b):
		if a["rank"] != b["rank"]:
			return a["rank"] < b["rank"]
		return a["index"] < b["index"])
	var out: Array = []
	for entry in indexed:
		out.append(entry["node"])
	return out
