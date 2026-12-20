class_name BoxAuthoring
extends Node2D

# Autoria visual de hitbox no treino (ideia do Fxll3n/FightEngine):
# desenha hitbox (vermelha) e hurtbox (verde) sobre o sprite para ajustar
# posicao/tamanho vendo a caixa, em vez de editar numero no escuro.
# A hurtbox atual e por postura (stand/crouch/air, PostureComponent), nao
# por frame de golpe: ela e mostrada, mas nao editada nem gravada aqui.

var hit_rect := Rect2()
var hurt_rect := Rect2()
var show_boxes := false

func set_boxes(hit: Rect2, hurt: Rect2, visible_boxes: bool) -> void:
	hit_rect = hit
	hurt_rect = hurt
	show_boxes = visible_boxes
	visible = visible_boxes
	queue_redraw()

func _draw() -> void:
	if not show_boxes:
		return
	if hurt_rect.size.x > 0.0 and hurt_rect.size.y > 0.0:
		draw_rect(hurt_rect, Color(0.2, 1.0, 0.35, 0.18), true)
		draw_rect(hurt_rect, Color(0.2, 1.0, 0.35, 0.95), false, 3.0)
	if hit_rect.size.x > 0.0 and hit_rect.size.y > 0.0:
		draw_rect(hit_rect, Color(1.0, 0.15, 0.1, 0.28), true)
		draw_rect(hit_rect, Color(1.0, 0.2, 0.15, 0.98), false, 3.0)
		draw_circle(hit_rect.get_center(), 5.0, Color(1.0, 0.85, 0.2, 0.95))

static func variant_fields(move_data, variant: String) -> Dictionary:
	if move_data != null and String(move_data.anim_close) != "":
		if variant == "far":
			return {"offset": "offset_far", "size": "size_far",
				"animation": String(move_data.anim_far), "label": "far"}
		return {"offset": "offset_close", "size": "size_close",
			"animation": String(move_data.anim_close), "label": "close"}
	return {"offset": "hitbox_offset", "size": "hitbox_size",
		"animation": String(move_data.animation_name) if move_data else "",
		"label": "hitbox"}

static func adjust_offset(offset: Vector2, delta: Vector2) -> Vector2:
	return offset + delta

static func adjust_size(size: Vector2, delta: Vector2) -> Vector2:
	return Vector2(maxf(size.x + delta.x, 4.0), maxf(size.y + delta.y, 4.0))

# Grava somente os campos da caixa escolhida. Com path_override, grava uma
# copia nesse caminho sem tocar no recurso real (usado pelos testes).
static func save_draft(move_data, variant: String, offset: Vector2,
		size: Vector2, path_override: String = "") -> Error:
	if move_data == null:
		return ERR_INVALID_PARAMETER
	var fields := variant_fields(move_data, variant)
	var target = move_data
	var path := path_override
	if path != "":
		target = move_data.duplicate(true)
	else:
		path = String(move_data.resource_path)
	if path == "":
		return ERR_FILE_NOT_FOUND
	var old_offset: Vector2 = target.get(fields["offset"])
	var old_size: Vector2 = target.get(fields["size"])
	target.set(fields["offset"], offset)
	target.set(fields["size"], size)
	var err := ResourceSaver.save(target, path)
	if err != OK and path_override == "":
		target.set(fields["offset"], old_offset)
		target.set(fields["size"], old_size)
	return err
