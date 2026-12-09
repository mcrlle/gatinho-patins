class_name Chest
extends Area2D
## Baú amarelo: ao ser tocado emite `collected` e some (GDD §7).

signal collected

const DESPAWN_X := -200.0
const BOB_AMPLITUDE := 4.0
const BOB_SPEED := 5.0

var speed_provider: Callable
var base_y := 0.0

var _t := 0.0
var _taken := false


func _ready() -> void:
	base_y = position.y
	body_entered.connect(_on_body_entered)


func _physics_process(delta: float) -> void:
	if speed_provider.is_valid():
		position.x -= speed_provider.call() * delta
	_t += delta
	position.y = base_y + sin(_t * BOB_SPEED) * BOB_AMPLITUDE
	if position.x < DESPAWN_X:
		queue_free()


func _on_body_entered(body: Node2D) -> void:
	if _taken or not (body is Player):
		return
	_taken = true
	set_deferred("monitoring", false)
	hide()
	collected.emit()
	queue_free()
