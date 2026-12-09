class_name Spawner
extends Node
## Gera obstáculos e baús por DISTÂNCIA percorrida (não por tempo), então pausa e
## câmera lenta não distorcem o ritmo. ARQ §3.6.
##
## Coordenadas: "arrival" = distância (px) em que o objeto chega ao X do jogador.
## O objeto nasce em x = PLAYER_X + (arrival - distância_atual).

signal chest_collected

const PLAYER_X := 200.0
const SPAWN_X := 1380.0
const LEAD_PX := SPAWN_X - PLAYER_X
const GROUND_Y := 600.0
const BASE_SPEED := 360.0
const PX_PER_METER := 50.0

const FIRST_OBSTACLE_ARRIVAL_PX := 1500.0
const MIN_GAP_PX := 380.0
const MAX_GAP_PX := 650.0
const PUDDLE_TO_BARRIER_EXTRA_PX := 300.0  # derrapagem desabilita agachar por 1 s

const FIRST_CHEST_M := Vector2(60, 80)
const CHEST_EVERY_M := 100.0
const CHEST_JITTER_M := 20.0
const SAFE_BEFORE_CHEST_PX := 150.0
const SAFE_AFTER_CHEST_PX := 450.0
const CHEST_LOW_HEIGHT := 24.0
const CHEST_HIGH_HEIGHT := 140.0
const CHEST_HALF_H := 16.0

const END_MARGIN_PX := 300.0  # nada novo chega ao jogador colado na linha de chegada

const WEIGHTS := {
	Obstacle.ObstacleType.HYDRANT: 40,
	Obstacle.ObstacleType.BARRIER: 35,
	Obstacle.ObstacleType.PUDDLE: 25,
}

@export var obstacle_scene: PackedScene
@export var chest_scene: PackedScene

var _speed: Callable
var _distance: Callable
var _goal_px := 25000.0

var _next_obstacle_arrival := FIRST_OBSTACLE_ARRIVAL_PX
var _next_type: Obstacle.ObstacleType
var _history: Array = []
var _next_chest_arrival := 0.0
var _last_chest_arrival := -INF

@onready var _hazards: Node2D = get_node("../Hazards")


func setup(speed_provider: Callable, distance_provider: Callable, goal_px: float) -> void:
	_speed = speed_provider
	_distance = distance_provider
	_goal_px = goal_px
	_next_chest_arrival = randf_range(FIRST_CHEST_M.x, FIRST_CHEST_M.y) * PX_PER_METER
	_next_type = _pick_type()


func _physics_process(_delta: float) -> void:
	if not _distance.is_valid():
		return
	var d: float = _distance.call()

	while d >= _next_chest_arrival - LEAD_PX:
		_spawn_chest(_next_chest_arrival, d)
		_last_chest_arrival = _next_chest_arrival
		var nxt := _next_chest_arrival \
			+ randf_range(CHEST_EVERY_M - CHEST_JITTER_M, CHEST_EVERY_M + CHEST_JITTER_M) * PX_PER_METER
		_next_chest_arrival = nxt if nxt < _goal_px - END_MARGIN_PX else INF

	while d >= _next_obstacle_arrival - LEAD_PX:
		_spawn_obstacle(_next_type, _next_obstacle_arrival, d)
		_schedule_next_obstacle()


func _schedule_next_obstacle() -> void:
	var prev_type := _next_type
	_next_type = _pick_type()
	var speed: float = _speed.call()
	var gap := randf_range(MIN_GAP_PX, MAX_GAP_PX) * (speed / BASE_SPEED)
	if _next_type == Obstacle.ObstacleType.BARRIER and prev_type == Obstacle.ObstacleType.PUDDLE:
		gap += PUDDLE_TO_BARRIER_EXTRA_PX
	var a := _avoid_chests(_next_obstacle_arrival + gap)
	_next_obstacle_arrival = a if a < _goal_px - END_MARGIN_PX else INF


## Zona segura: nada a 150 px antes nem a 450 px depois de um baú.
func _avoid_chests(arrival: float) -> float:
	for c in [_last_chest_arrival, _next_chest_arrival]:
		if arrival > c - SAFE_BEFORE_CHEST_PX and arrival < c + SAFE_AFTER_CHEST_PX:
			arrival = c + SAFE_AFTER_CHEST_PX
	return arrival


func _pick_type() -> Obstacle.ObstacleType:
	var t: Obstacle.ObstacleType
	while true:
		t = _weighted_pick()
		var three_in_row: bool = _history.size() >= 2 and _history[-1] == t and _history[-2] == t
		if not three_in_row:
			break
	_history.append(t)
	if _history.size() > 2:
		_history.pop_front()
	return t


func _weighted_pick() -> Obstacle.ObstacleType:
	var total := 0
	for w in WEIGHTS.values():
		total += w
	var roll := randi() % total
	for k in WEIGHTS:
		roll -= WEIGHTS[k]
		if roll < 0:
			return k
	return Obstacle.ObstacleType.HYDRANT


func _spawn_obstacle(type: Obstacle.ObstacleType, arrival: float, d: float) -> void:
	var o: Obstacle = obstacle_scene.instantiate()
	o.type = type
	o.speed_provider = _speed
	o.position = Vector2(PLAYER_X + arrival - d, GROUND_Y)
	_hazards.add_child(o)


func _spawn_chest(arrival: float, d: float) -> void:
	var c: Chest = chest_scene.instantiate()
	var h := CHEST_LOW_HEIGHT if randf() < 0.5 else CHEST_HIGH_HEIGHT
	c.position = Vector2(PLAYER_X + arrival - d, GROUND_Y - h - CHEST_HALF_H)
	c.speed_provider = _speed
	c.collected.connect(func() -> void: chest_collected.emit())
	_hazards.add_child(c)
