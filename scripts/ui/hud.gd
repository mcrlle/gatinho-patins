class_name GameHUD
extends Control
## HUD minimalista: distância/meta, pontos e item ativo (GDD §11.2).

@onready var _distance: Label = $DistanceLabel
@onready var _progress: ProgressBar = $Progress
@onready var _score: Label = $ScoreLabel
@onready var _item_icon: Node2D = $ItemIcon
@onready var _item_label: Label = $ItemLabel


func update_values(distance_m: float, goal_m: float, score: int) -> void:
	_distance.text = "%dm / %dm" % [int(distance_m), int(goal_m)]
	_progress.value = clampf(distance_m / goal_m, 0.0, 1.0)
	_score.text = "Pontos: %d" % score


func set_item(id: ItemData.Id) -> void:
	for c in _item_icon.get_children():
		_item_icon.remove_child(c)
		c.queue_free()
	_item_label.text = ItemData.info(id)["name"]
	if id != ItemData.Id.NONE:
		_item_icon.add_child(ItemData.build_icon(id, 28.0))
