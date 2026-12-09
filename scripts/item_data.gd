class_name ItemData
extends RefCounted
## Fonte única de verdade dos itens (GDD §8). Apenas dados e funções estáticas.

enum Id { NONE, BOX, FEATHER, YARN }

const PICKABLE := [Id.BOX, Id.FEATHER, Id.YARN]

const CATALOG := {
	Id.BOX: {
		"name": "Caixa de Papelão",
		"plus": "Absorve 1 batida",
		"minus": "Pulo 15% mais baixo",
		"color": Color("#A0703C"),
	},
	Id.FEATHER: {
		"name": "Pena",
		"plus": "Gravidade -30%: saltos longos",
		"minus": "Demora mais para cair",
		"color": Color("#F2F2F2"),
	},
	Id.YARN: {
		"name": "Novelo de Lã",
		"plus": "Pontos x2",
		"minus": "Pista 15% mais rápida",
		"color": Color("#FF8FB1"),
	},
}

const NONE_INFO := {"name": "Sem item", "plus": "", "minus": "", "color": Color("#9E9E9E")}

const BOX_JUMP_MULT := 0.9219544  # sqrt(0.85): altura do pulo (∝ v²) cai exatamente 15%
const FEATHER_GRAVITY_MULT := 0.7
const YARN_SPEED_MULT := 1.15
const YARN_SCORE_MULT := 2.0


static func info(id: Id) -> Dictionary:
	return CATALOG.get(id, NONE_INFO)


static func jump_mult(id: Id) -> float:
	return BOX_JUMP_MULT if id == Id.BOX else 1.0


static func gravity_mult(id: Id) -> float:
	return FEATHER_GRAVITY_MULT if id == Id.FEATHER else 1.0


static func speed_mult(id: Id) -> float:
	return YARN_SPEED_MULT if id == Id.YARN else 1.0


static func score_mult(id: Id) -> float:
	return YARN_SCORE_MULT if id == Id.YARN else 1.0


## Ícone geométrico centrado na origem; reutilizado no HUD, nas cartas e acima do gato.
static func build_icon(id: Id, s: float = 32.0) -> Node2D:
	var root := Node2D.new()
	match id:
		Id.BOX:
			root.add_child(_poly(_rect_points(s + 4.0, s + 4.0), Color("#5C3D1E")))
			root.add_child(_poly(_rect_points(s, s), info(id)["color"]))
			root.add_child(_poly(_rect_points(s * 1.15, s * 0.14), Color("#D9B48A"), PI / 4.0))
			root.add_child(_poly(_rect_points(s * 1.15, s * 0.14), Color("#D9B48A"), -PI / 4.0))
		Id.FEATHER:
			var outline := _poly(_diamond_points(s * 0.27, s * 0.62), Color("#8A8A8A"))
			var body := _poly(_diamond_points(s * 0.22, s * 0.56), info(id)["color"])
			var spine := _poly(_rect_points(s * 0.06, s * 1.1), Color("#8A8A8A"))
			for p in [outline, body, spine]:
				p.rotation = 0.5
				root.add_child(p)
		Id.YARN:
			root.add_child(_poly(_circle_points(s * 0.5 + 2.0), Color("#B4456A")))
			root.add_child(_poly(_circle_points(s * 0.5), info(id)["color"]))
			root.add_child(_poly(_rect_points(s * 0.8, s * 0.08), Color("#D6648A"), 0.6))
			root.add_child(_poly(_rect_points(s * 0.8, s * 0.08), Color("#D6648A"), -0.4))
		_:
			pass
	return root


static func _poly(points: PackedVector2Array, color: Color, rot: float = 0.0) -> Polygon2D:
	var p := Polygon2D.new()
	p.polygon = points
	p.color = color
	p.rotation = rot
	return p


static func _rect_points(w: float, h: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(-w / 2.0, -h / 2.0), Vector2(w / 2.0, -h / 2.0),
		Vector2(w / 2.0, h / 2.0), Vector2(-w / 2.0, h / 2.0),
	])


static func _diamond_points(half_w: float, half_h: float) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(0, -half_h), Vector2(half_w, 0), Vector2(0, half_h), Vector2(-half_w, 0),
	])


static func _circle_points(r: float, sides: int = 16) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in sides:
		var a := TAU * i / sides
		pts.append(Vector2(cos(a), sin(a)) * r)
	return pts
