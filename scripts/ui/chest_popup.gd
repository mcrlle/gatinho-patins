class_name ChestPopup
extends Control
## Pop-up do congelamento tático. Roda com PROCESS_MODE_WHEN_PAUSED (ARQ §3.7).

signal item_chosen(item_id: ItemData.Id, decision_ms: int)

const INPUT_LOCK_MS := 250  # evita escolha acidental com o mesmo toque/tecla do pulo
const CARD_SIZE := Vector2(260, 320)
const CARD_PADDING := 16.0
const COLOR_PLUS := Color("#27AE60")
const COLOR_MINUS := Color("#EB5757")
const COLOR_BORDER := Color("#BDBDBD")
const COLOR_HOVER := Color("#F2C94C")
const COLOR_TEXT := Color("#1F2933")
const COLOR_MUTED := Color("#828282")
const COLOR_EQUIPPED := Color("#C99A06")

@onready var _dim: ColorRect = $Dim
@onready var _cards_box: HBoxContainer = $Cards

var _options: Array = []
var _opened_at_ms := 0
var _is_open := false


func _ready() -> void:
	hide()


func open(current_item: ItemData.Id) -> void:
	_options = ItemData.PICKABLE.duplicate()
	_options.shuffle()
	for c in _cards_box.get_children():
		_cards_box.remove_child(c)
		c.queue_free()
	for i in _options.size():
		_cards_box.add_child(_build_card(i, _options[i], _options[i] == current_item))

	_opened_at_ms = Time.get_ticks_msec()
	_is_open = true
	show()
	_dim.modulate.a = 0.0
	_cards_box.modulate.a = 0.0
	var tw := create_tween().set_parallel(true)
	tw.tween_property(_dim, "modulate:a", 1.0, 0.15)
	# Cartas terminam de aparecer junto com o fim da trava de input.
	tw.tween_property(_cards_box, "modulate:a", 1.0, INPUT_LOCK_MS / 1000.0)


func _unhandled_input(event: InputEvent) -> void:
	if not _is_open:
		return
	for i in _options.size():
		if event.is_action_pressed("pick_%d" % (i + 1)):
			get_viewport().set_input_as_handled()
			_choose(i)
			return


func _choose(index: int) -> void:
	if not _is_open:
		return
	var elapsed := Time.get_ticks_msec() - _opened_at_ms
	if elapsed < INPUT_LOCK_MS:
		return
	_is_open = false
	hide()
	item_chosen.emit(_options[index], elapsed)


func _on_card_gui_input(event: InputEvent, index: int) -> void:
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT:
		_choose(index)


func _set_card_hover(style: StyleBoxFlat, hovered: bool) -> void:
	style.border_color = COLOR_HOVER if hovered else COLOR_BORDER
	style.set_border_width_all(6 if hovered else 3)


func _build_card(index: int, id: ItemData.Id, equipped: bool) -> PanelContainer:
	var data := ItemData.info(id)
	var card := PanelContainer.new()
	card.custom_minimum_size = CARD_SIZE
	card.mouse_filter = Control.MOUSE_FILTER_STOP
	var style := StyleBoxFlat.new()
	style.bg_color = Color.WHITE
	style.border_color = COLOR_BORDER
	style.set_border_width_all(3)
	style.set_corner_radius_all(12)
	style.set_content_margin_all(CARD_PADDING)
	card.add_theme_stylebox_override("panel", style)
	card.gui_input.connect(_on_card_gui_input.bind(index))
	card.mouse_entered.connect(_set_card_hover.bind(style, true))
	card.mouse_exited.connect(_set_card_hover.bind(style, false))

	var vb := VBoxContainer.new()
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_theme_constant_override("separation", 8)
	card.add_child(vb)

	var top := HBoxContainer.new()
	top.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_label("[%d]" % (index + 1), 18, COLOR_MUTED))
	var spacer := Control.new()
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top.add_child(spacer)
	if equipped:
		top.add_child(_label("EQUIPADO", 16, COLOR_EQUIPPED))
	vb.add_child(top)

	var icon_holder := Control.new()
	icon_holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	icon_holder.custom_minimum_size = Vector2(0, 90)
	var icon := ItemData.build_icon(id, 56.0)
	icon.position = Vector2((CARD_SIZE.x - CARD_PADDING * 2.0) * 0.5, 45)
	icon_holder.add_child(icon)
	vb.add_child(icon_holder)

	var name_label := _label(data["name"], 24, COLOR_TEXT)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vb.add_child(name_label)
	vb.add_child(_label("+ " + data["plus"], 18, COLOR_PLUS))
	vb.add_child(_label("- " + data["minus"], 18, COLOR_MINUS))
	return card


func _label(text: String, font_size: int, color: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", color)
	return l
