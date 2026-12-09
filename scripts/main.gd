class_name Main
extends Node2D
## Orquestrador: máquina de estados, velocidade, distância, pontos e métricas da sessão.
## Único lugar que altera get_tree().paused (ARQ §5).

enum GameState { START, RUNNING, TACTICAL_FREEZE, RESUMED, GAME_OVER }

signal state_changed(new_state: GameState)
signal item_changed(item_id: ItemData.Id)

const PX_PER_METER := 50.0
const GOAL_M := 500.0
const BASE_SPEED := 360.0
const MAX_SPEED := 480.0
const GRACE_DURATION := 0.5  # segundos REAIS
const GRACE_START_SCALE := 0.3
const GRACE_INVULN_MARGIN := 0.1
const PAUSED_STATES := [GameState.START, GameState.TACTICAL_FREEZE, GameState.GAME_OVER]

## Ferramenta de playtest (F2). `static` para sobreviver ao reload da cena.
static var freeze_mode_enabled := true

@onready var player: Player = $World/Player
@onready var spawner: Spawner = $World/Spawner
@onready var speed_lines: Node2D = $World/SpeedLines
@onready var ground_marks: Node2D = $World/GroundMarks
@onready var hud: GameHUD = $UI/HUD
@onready var chest_popup: ChestPopup = $UI/ChestPopup
@onready var start_overlay: StartOverlay = $UI/StartOverlay
@onready var game_over: GameOverScreen = $UI/GameOver

var state: GameState = GameState.START
var distance_px := 0.0
var score := 0.0
var active_item: ItemData.Id = ItemData.Id.NONE
var stats := {}

var _grace_tween: Tween
var _decor: Array[Dictionary] = []


func _ready() -> void:
	Engine.time_scale = 1.0  # time_scale é global e sobrevive ao reload
	_ensure_input_map()
	_build_decor()

	spawner.setup(get_current_speed, get_distance_px, GOAL_M * PX_PER_METER)
	spawner.chest_collected.connect(_on_chest_collected)
	player.died.connect(_on_player_died)
	player.shield_consumed.connect(_on_shield_consumed)
	player.slipped.connect(_on_player_slipped)
	chest_popup.item_chosen.connect(_on_item_chosen)
	start_overlay.start_pressed.connect(_on_start_pressed)
	start_overlay.mode_toggled.connect(_on_mode_toggled)
	start_overlay.set_mode(freeze_mode_enabled)
	game_over.restart_pressed.connect(_on_restart_pressed)
	item_changed.connect(hud.set_item)

	_reset_stats()
	hud.update_values(0.0, GOAL_M, 0)
	hud.set_item(ItemData.Id.NONE)
	_set_state(GameState.START)


func _physics_process(delta: float) -> void:
	if state != GameState.RUNNING and state != GameState.RESUMED:
		return
	var dx := get_current_speed() * delta
	distance_px += dx
	score += dx / PX_PER_METER * ItemData.score_mult(active_item)
	stats["run_time_s"] += delta / Engine.time_scale  # delta vem escalado; guardamos tempo real
	_scroll_decor(dx)
	hud.update_values(get_distance_m(), GOAL_M, int(score))
	if get_distance_m() >= GOAL_M:
		_end_run(true, "")


# --- Consultas -------------------------------------------------------------

func get_current_speed() -> float:
	var t := clampf(distance_px / (GOAL_M * PX_PER_METER), 0.0, 1.0)
	return lerpf(BASE_SPEED, MAX_SPEED, t) * ItemData.speed_mult(active_item) \
		* player.get_slip_speed_mult()


func get_distance_px() -> float:
	return distance_px


func get_distance_m() -> float:
	return distance_px / PX_PER_METER


# --- Máquina de estados ----------------------------------------------------

func _set_state(s: GameState) -> void:
	state = s
	get_tree().paused = s in PAUSED_STATES
	state_changed.emit(s)


func _on_start_pressed() -> void:
	if state != GameState.START:
		return
	_reset_stats()
	_set_state(GameState.RUNNING)


func _on_mode_toggled(enabled: bool) -> void:
	freeze_mode_enabled = enabled


func _on_chest_collected() -> void:
	if state != GameState.RUNNING and state != GameState.RESUMED:
		return
	stats["chests_opened"] += 1

	if not freeze_mode_enabled:
		# Grupo de controle: item aleatório, sem congelar.
		var id: ItemData.Id = ItemData.PICKABLE.pick_random()
		stats["items_chosen"].append(ItemData.info(id)["name"])
		_equip(id)
		return

	if _grace_tween:
		_grace_tween.kill()
	_set_state(GameState.TACTICAL_FREEZE)
	chest_popup.open(active_item)


func _on_item_chosen(id: ItemData.Id, decision_ms: int) -> void:
	if state != GameState.TACTICAL_FREEZE:
		return
	stats["decision_times_ms"].append(decision_ms)
	stats["items_chosen"].append(ItemData.info(id)["name"])
	_equip(id)
	_set_state(GameState.RESUMED)
	player.on_resume(GRACE_DURATION + GRACE_INVULN_MARGIN)
	_start_grace()


func _start_grace() -> void:
	Engine.time_scale = GRACE_START_SCALE
	# ignore_time_scale: a rampa dura 0,5 s REAIS, não 0,5 s em câmera lenta.
	_grace_tween = create_tween().set_ignore_time_scale(true)
	_grace_tween.tween_property(Engine, "time_scale", 1.0, GRACE_DURATION) \
		.set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)
	_grace_tween.tween_callback(_on_grace_finished)


func _on_grace_finished() -> void:
	Engine.time_scale = 1.0
	if state == GameState.RESUMED:
		_set_state(GameState.RUNNING)


func _on_player_died(obstacle_name: String) -> void:
	# Só morre em RUNNING (em RESUMED o jogador é invulnerável; baú+obstáculo no mesmo frame: baú vence).
	if state != GameState.RUNNING:
		return
	_end_run(false, obstacle_name)


func _on_shield_consumed() -> void:
	stats["shields_used"] += 1
	_equip(ItemData.Id.NONE)


func _on_player_slipped() -> void:
	stats["slips"] += 1


func _on_restart_pressed() -> void:
	Engine.time_scale = 1.0
	get_tree().paused = false
	get_tree().reload_current_scene()


func _equip(id: ItemData.Id) -> void:
	active_item = id
	player.set_item(id)
	item_changed.emit(id)


func _end_run(won: bool, cause: String) -> void:
	if _grace_tween:
		_grace_tween.kill()
	Engine.time_scale = 1.0
	stats["result"] = "VITÓRIA" if won else "DERROTA"
	stats["cause"] = cause
	stats["distance_m"] = minf(get_distance_m(), GOAL_M)
	stats["score"] = int(score)
	var times: Array = stats["decision_times_ms"]
	if not times.is_empty():
		stats["decision_avg_ms"] = int(times.reduce(func(a, b): return a + b, 0) / float(times.size()))
		stats["decision_min_ms"] = times.min()
		stats["decision_max_ms"] = times.max()
	_set_state(GameState.GAME_OVER)
	game_over.show_result(won, cause, stats)
	print(_stats_csv())


# --- Métricas --------------------------------------------------------------

func _reset_stats() -> void:
	stats = {
		"mode": "Pausa" if freeze_mode_enabled else "Sem Pausa",
		"result": "",
		"cause": "",
		"distance_m": 0.0,
		"score": 0,
		"run_time_s": 0.0,
		"chests_opened": 0,
		"decision_times_ms": [],
		"decision_avg_ms": 0,
		"decision_min_ms": 0,
		"decision_max_ms": 0,
		"items_chosen": [],
		"shields_used": 0,
		"slips": 0,
	}


func _stats_csv() -> String:
	var fields := [
		"PLAYTEST", stats["mode"], stats["result"], stats["cause"],
		"%.1f" % stats["distance_m"], stats["score"], "%.1f" % stats["run_time_s"],
		stats["chests_opened"], stats["decision_avg_ms"], stats["decision_min_ms"],
		stats["decision_max_ms"], ">".join(PackedStringArray(stats["items_chosen"])),
		stats["shields_used"], stats["slips"],
	]
	return ";".join(PackedStringArray(fields.map(func(v): return str(v))))


# --- Decoração (sensação de velocidade) ------------------------------------

func _build_decor() -> void:
	for i in 10:
		var r := _decor_rect(speed_lines, Vector2(randf_range(60, 160), 4),
			Vector2(randf_range(0, 1480), randf_range(90, 520)), Color(1, 1, 1, 0.6))
		_decor.append({"node": r, "factor": 0.35, "span": 1480.0})
	for i in 9:
		var r := _decor_rect(ground_marks, Vector2(70, 6), Vector2(i * 160.0, 650),
			Color(0.55, 0.55, 0.55))
		_decor.append({"node": r, "factor": 1.0, "span": 1440.0})


func _decor_rect(parent: Node, size: Vector2, pos: Vector2, color: Color) -> ColorRect:
	var r := ColorRect.new()
	r.size = size
	r.position = pos
	r.color = color
	r.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(r)
	return r


func _scroll_decor(dx: float) -> void:
	for d in _decor:
		var n: ColorRect = d["node"]
		n.position.x -= dx * d["factor"]
		if n.position.x + n.size.x < 0.0:
			n.position.x += d["span"]


## Fallback: garante as ações caso o Input Map do project.godot seja editado/perdido.
func _ensure_input_map() -> void:
	var defs := {
		"jump": [KEY_SPACE, KEY_UP, KEY_W],
		"crouch": [KEY_DOWN, KEY_S],
		"pick_1": [KEY_1, KEY_KP_1],
		"pick_2": [KEY_2, KEY_KP_2],
		"pick_3": [KEY_3, KEY_KP_3],
		"confirm": [KEY_ENTER, KEY_KP_ENTER],
		"toggle_mode": [KEY_F2],
	}
	for action in defs:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for k in defs[action]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(action, ev)
