class_name Obstacle
extends Area2D
## Uma cena para os 3 obstáculos; o enum define forma, hitbox e letalidade (GDD §6).
## Origem = ponto no chão, centro horizontal.

enum ObstacleType { HYDRANT, BARRIER, PUDDLE }

const DESPAWN_X := -200.0
const BARRIER_GAP := 46.0  # vão sob a barreira: agachado (32) passa, de pé (64) bate

@export var type: ObstacleType = ObstacleType.HYDRANT

var is_lethal := true
var display_name := ""
var speed_provider: Callable

var _touched := false

@onready var _shape_node: CollisionShape2D = $CollisionShape2D
@onready var _visual: Node2D = $Visual


func _ready() -> void:
	body_entered.connect(_on_body_entered)
	var shape := RectangleShape2D.new()
	match type:
		ObstacleType.HYDRANT:
			display_name = "Hidrante"
			_add_rect(Vector2(-20, -50), Vector2(40, 50), Color("#EB5757"))
			_add_rect(Vector2(-28, -38), Vector2(56, 8), Color("#B83A3A"))
			_add_rect(Vector2(-26, -60), Vector2(52, 10), Color("#B83A3A"))
			shape.size = Vector2(34, 52)  # um pouco menor que o visual: perdoa raspões
			_shape_node.position = Vector2(0, -26)
		ObstacleType.BARRIER:
			display_name = "Barreira Suspensa"
			var top := BARRIER_GAP + 148.0
			_add_rect(Vector2(-26, -600), Vector2(4, 600 - top), Color("#6B6B6B"))
			_add_rect(Vector2(22, -600), Vector2(4, 600 - top), Color("#6B6B6B"))
			_add_rect(Vector2(-32, -top), Vector2(64, 150), Color("#9B51E0"))
			_add_rect(Vector2(-32, -BARRIER_GAP - 12), Vector2(64, 10), Color("#6D2FA6"))
			# A hitbox vai até o topo da tela (cordas incluídas): não dá para pular por cima.
			var h := 600.0 - BARRIER_GAP
			shape.size = Vector2(60, h)
			_shape_node.position = Vector2(0, -BARRIER_GAP - h * 0.5)
		ObstacleType.PUDDLE:
			display_name = "Poça d'Água"
			is_lethal = false
			_add_rect(Vector2(-60, -8), Vector2(120, 8), Color("#2D9CDB"))
			_add_rect(Vector2(-40, -7), Vector2(30, 3), Color("#8FD3F7"))
			_add_rect(Vector2(15, -6), Vector2(20, 2), Color("#8FD3F7"))
			shape.size = Vector2(110, 10)
			_shape_node.position = Vector2(0, -5)
	_shape_node.shape = shape


func _physics_process(delta: float) -> void:
	if speed_provider.is_valid():
		position.x -= speed_provider.call() * delta
	if position.x < DESPAWN_X:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if _touched or not (body is Player):
		return
	_touched = true
	(body as Player).hit_by(self)


## Escudo absorveu a batida: o obstáculo fica "fantasma" e segue rolando.
func on_absorbed() -> void:
	set_deferred("monitoring", false)
	var tw := create_tween()
	tw.tween_property(_visual, "modulate:a", 0.25, 0.15)


func _add_rect(pos: Vector2, size: Vector2, color: Color) -> void:
	var r := ColorRect.new()
	r.position = pos
	r.size = size
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_visual.add_child(r)
