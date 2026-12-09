class_name ThrowMove
extends MoveComponent

# Throw normal: LK + HP simultaneos (decisao do Everton).
# Fica antes do NormalMoves na MoveList, entao tem prioridade sobre os
# normais e consome os dois botoes pra nao sair soco/chute junto.
# O grab em si e do NormalThrowState (type_dim "throw" liga is_throw).

func _ready() -> void:
	if allowed_tags.is_empty():
		allowed_tags = ["Grounded"]

func check_execution_query(buffer: InputBuffer) -> Dictionary:
	if buffer.fighter:
		var fsm = buffer.fighter.get_component("StateMachine")
		if fsm:
			var tags = fsm.get_tags()
			if "Attacking" in tags or "Dashing" in tags or "Dodge" in tags:
				return {}
	if not buffer.simultaneous or not buffer.simultaneous.is_simultaneous_buffered(["kick_light", "punch_heavy"]):
		return {}
	buffer.simultaneous.consume_simultaneous(["kick_light", "punch_heavy"])
	return {"type": "throw", "stance": "ground", "direction": "any"}
