class_name Player
extends CharacterBody2D
## Gatinho: fixo em X, só se move na vertical (pular / agachar). GDD §2–3, ARQ §3.3.

signal died(obstacle_name: String)
signal shield_consumed
signal slipped

const GRAVITY := 2400.0
const JUMP_VELOCITY := -900.0
const FAST_FALL_MULT := 2.0
const COYOTE_TIME := 0.08
const JUMP_BUFFER := 0.12
const SLIP_DURATION := 1.0
const SLIP_SPEED_BONUS := 0.25
const SLIP_TILT := -0.26  # ~15° para trás
const SLIP_TINT := Color(0.6, 0.8, 1.0)
const SHIELD_INVULN_S := 0.6
const STAND_SIZE := Vector2(48, 64)
const CROUCH_SIZE := Vector2(48, 32)
const FIXED_X := 200.0
const INDICATOR_Y := -100.0
const MOUSE_POINTER_ID := -100

@onready var _shape: CollisionShape2D = $CollisionShape2D
@onready var _rect: RectangleShape2D = $CollisionShape2D.shape
@onready var _visual: Node2D = $Visual
@onready var _indicator: Node2D = $ItemIndicator

var item: ItemData.Id = ItemData.Id.NONE
var is_crouching := false
var slip_time_left := 0.0

var _invuln_until_ms := 0
var _coyote_left := 0.0
var _jump_buffer_left := 0.0
var _crouch_pointers := {}  # ids de toque/mouse segurando a metade inferior
var _bob_t := 0.0


func _physics_process(delta: float) -> void:
	if Input.is_action_just_pressed("jump"):
		_jump_buffer_left = JUMP_BUFFER

	var wants_crouch := (Input.is_action_pressed("crouch") or not _crouch_pointers.is_empty()) \
		and slip_time_left <= 0.0

	if is_on_floor():
		_coyote_left = COYOTE_TIME
	else:
		_coyote_left -= delta
		var g := GRAVITY * ItemData.gravity_mult(item)
		if wants_crouch:
			g *= FAST_FALL_MULT
		velocity.y += g * delta

	_jump_buffer_left -= delta
	if _jump_buffer_left > 0.0 and _coyote_left > 0.0:
		velocity.y = JUMP_VELOCITY * ItemData.jump_mult(item)
		_jump_buffer_left = 0.0
		_coyote_left = 0.0

	_set_crouch(wants_crouch)
	velocity.x = 0.0
	move_and_slide()
	position.x = FIXED_X

	if slip_time_left > 0.0:
		slip_time_left = maxf(slip_time_left - delta, 0.0)
	_update_feedback()


func _process(delta: float) -> void:
	_bob_t += delta
	_indicator.position.y = INDICATOR_Y + sin(_bob_t * 4.0) * 3.0


## Toque/mouse na pista. Cliques consumidos pela UI não chegam aqui.
func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		_handle_pointer(event.index, event.pressed, event.position)
	elif event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT \
			and event.device != InputEvent.DEVICE_ID_EMULATION:
		# Eventos de mouse emulados a partir de toque são ignorados (o toque já foi tratado).
		_handle_pointer(MOUSE_POINTER_ID, event.pressed, event.position)


func _handle_pointer(id: int, pressed: bool, pos: Vector2) -> void:
	var half := get_viewport().get_visible_rect().size.y * 0.5
	if pressed:
		if pos.y < half:
			_jump_buffer_left = JUMP_BUFFER
		else:
			_crouch_pointers[id] = true
	else:
		_crouch_pointers.erase(id)
	get_viewport().set_input_as_handled()


func _set_crouch(on: bool) -> void:
	if on == is_crouching:
		return
	is_crouching = on
	var size := CROUCH_SIZE if on else STAND_SIZE
	_rect.size = size
	_shape.position.y = -size.y * 0.5  # hitbox ancorada nos pés
	_visual.scale = Vector2(1.15, 0.5) if on else Vector2.ONE


func _update_feedback() -> void:
	var c := SLIP_TINT if slip_time_left > 0.0 else Color.WHITE
	if is_invulnerable():
		c.a = 0.35 if int(Time.get_ticks_msec() / 80.0) % 2 == 0 else 1.0
	_visual.modulate = c
	_visual.rotation = SLIP_TILT if slip_time_left > 0.0 else 0.0


func set_item(id: ItemData.Id) -> void:
	item = id
	for c in _indicator.get_children():
		c.queue_free()
	if id == ItemData.Id.NONE:
		return
	_indicator.add_child(ItemData.build_icon(id, 22.0))
	_indicator.scale = Vector2(0.2, 0.2)
	var tw := create_tween().set_ignore_time_scale(true)
	tw.tween_property(_indicator, "scale", Vector2.ONE, 0.3) \
		.set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Chamado ao sair do congelamento: descarta input velho e dá invulnerabilidade.
func on_resume(invuln_s: float) -> void:
	_jump_buffer_left = 0.0
	_crouch_pointers.clear()  # soltar o dedo durante a pausa não chega aqui
	set_invulnerable(invuln_s)


func is_invulnerable() -> bool:
	return Time.get_ticks_msec() < _invuln_until_ms


func set_invulnerable(seconds: float) -> void:
	_invuln_until_ms = maxi(_invuln_until_ms, Time.get_ticks_msec() + int(seconds * 1000.0))


func get_slip_speed_mult() -> float:
	return 1.0 + SLIP_SPEED_BONUS * (slip_time_left / SLIP_DURATION)


func hit_by(obstacle: Obstacle) -> void:
	if not obstacle.is_lethal:
		slip_time_left = SLIP_DURATION
		slipped.emit()
		return
	if is_invulnerable():
		return
	if item == ItemData.Id.BOX:
		set_item(ItemData.Id.NONE)
		set_invulnerable(SHIELD_INVULN_S)
		obstacle.on_absorbed()
		shield_consumed.emit()
		return
	died.emit(obstacle.display_name)
