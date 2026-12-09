class_name StartOverlay
extends Control
## Tela inicial autoexplicativa + alternador do modo de playtest (F2). GDD §11.1, §12.

signal start_pressed
signal mode_toggled(enabled: bool)

@onready var _mode_label: Label = $ModeLabel
@onready var _button: Button = $PlayButton

var _freeze_enabled := true


func _ready() -> void:
	_button.pressed.connect(_start)


func set_mode(enabled: bool) -> void:
	_freeze_enabled = enabled
	_mode_label.text = "[F2] Modo Baú: %s" % (
		"Pausa + escolha (padrão)" if enabled else "Sem Pausa, item aleatório (controle)")


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event.is_action_pressed("confirm"):
		get_viewport().set_input_as_handled()
		_start()
	elif event.is_action_pressed("toggle_mode"):
		get_viewport().set_input_as_handled()
		set_mode(not _freeze_enabled)
		mode_toggled.emit(_freeze_enabled)


func _start() -> void:
	if not visible:
		return
	hide()
	start_pressed.emit()
