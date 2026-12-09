class_name GameOverScreen
extends Control
## Tela de vitória/derrota com Resumo da Sessão para playtest (GDD §11.4).

signal restart_pressed

const INPUT_LOCK_MS := 600  # evita reiniciar sem querer com input que vinha da corrida

@onready var _title: Label = $Title
@onready var _summary: Label = $Summary
@onready var _button: Button = $RestartButton

var _shown_at_ms := 0


func _ready() -> void:
	hide()
	_button.pressed.connect(_request_restart)


func show_result(won: bool, cause: String, stats: Dictionary) -> void:
	_title.text = "VITÓRIA! Você chegou aos 500m" if won else "Ops! Bateu: %s" % cause
	_title.add_theme_color_override("font_color", Color("#6FCF97") if won else Color("#EB5757"))
	_summary.text = _format(stats)
	_shown_at_ms = Time.get_ticks_msec()
	show()


func _unhandled_input(event: InputEvent) -> void:
	if visible and event.is_action_pressed("confirm"):
		get_viewport().set_input_as_handled()
		_request_restart()


func _request_restart() -> void:
	if Time.get_ticks_msec() - _shown_at_ms < INPUT_LOCK_MS:
		return
	restart_pressed.emit()


func _format(s: Dictionary) -> String:
	var lines: PackedStringArray = []
	lines.append("RESUMO DA SESSÃO   (modo baú: %s)" % s["mode"])
	lines.append("")
	var result: String = s["result"]
	if s["cause"] != "":
		result += " (%s)" % s["cause"]
	lines.append("Resultado: %s" % result)
	lines.append("Distância: %d m / 500 m      Pontos: %d" % [int(s["distance_m"]), s["score"]])
	lines.append("Tempo de corrida: %.1f s" % s["run_time_s"])
	lines.append("Baús abertos: %d" % s["chests_opened"])
	var times: Array = s["decision_times_ms"]
	if times.is_empty():
		lines.append("Decisão no pop-up: -")
	else:
		lines.append("Decisão no pop-up: média %.2f s  (mín %.2f s / máx %.2f s)" % [
			s["decision_avg_ms"] / 1000.0, s["decision_min_ms"] / 1000.0, s["decision_max_ms"] / 1000.0])
	var items: Array = s["items_chosen"]
	lines.append("Itens escolhidos: %s" % (" > ".join(PackedStringArray(items)) if not items.is_empty() else "-"))
	lines.append("Escudos usados: %d      Derrapagens: %d" % [s["shields_used"], s["slips"]])
	return "\n".join(lines)
