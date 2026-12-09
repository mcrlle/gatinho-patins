# 02 — Arquitetura Técnica (Godot 4.x / GDScript)

Alvo: **Godot 4.3+**, renderer `gl_compatibility` (roda em qualquer máquina e no export web).

## 1. Configuração do projeto (`project.godot`)
- `application/run/main_scene = "res://scenes/main.tscn"`
- `display/window/size/viewport_width = 1280`, `viewport_height = 720`
- `display/window/stretch/mode = "canvas_items"`, `aspect = "keep"`
- `input_devices/pointing/emulate_mouse_from_touch = true` (padrão; toque vira clique para a UI)
- `rendering/renderer/rendering_method = "gl_compatibility"`
- Camadas de física 2D nomeadas: `1 = world` (chão), `2 = player`, `3 = hazards` (obstáculos e baús)

### 1.1 Input Map
| Ação | Eventos |
|---|---|
| `jump` | Espaço, Seta Cima, W |
| `crouch` | Seta Baixo, S |
| `pick_1` / `pick_2` / `pick_3` | 1 / 2 / 3 (linha de cima e numpad) |
| `confirm` | Enter, Enter do numpad |
| `toggle_mode` | F2 (ferramenta de playtest) |

Mouse/toque na pista **não** usam Input Map: são tratados em `player.gd::_unhandled_input` (para que cliques consumidos pela UI não façam o gato pular).

---

## 2. Árvore de cenas

### 2.1 `scenes/main.tscn` — `Main` (Node2D, `main.gd`)
```
Main (Node2D) ............................ process_mode = ALWAYS   ← máquina de estados nunca congela
├── World (Node2D) ....................... process_mode = PAUSABLE  ← tudo que "anda"
│   ├── Sky (ColorRect 1280×600, #BEE3F8)
│   ├── SpeedLines (Node2D) .............. faixas finas que rolam p/ dar sensação de velocidade
│   ├── Ground (StaticBody2D, layer world)
│   │   ├── CollisionShape2D (Rect 1280×120, centro y=660)
│   │   └── ColorRect (#4F4F4F, y 600–720)
│   ├── Player (instância player.tscn, pos x=200)
│   ├── Hazards (Node2D) ................. contêiner de obstáculos e baús instanciados
│   └── Spawner (Node, spawner.gd)
└── UI (CanvasLayer, layer=10) ........... process_mode = ALWAYS
    ├── HUD (instância hud.tscn) ......... PAUSABLE (só atualiza durante a corrida)
    ├── ChestPopup (instância) ........... WHEN_PAUSED  ← exigência da hipótese
    ├── StartOverlay (instância) ......... ALWAYS
    └── GameOver (instância) ............. ALWAYS
```

### 2.2 `scenes/player.tscn` — `Player` (CharacterBody2D, `player.gd`, layer player, mask world+hazards)
```
Player (CharacterBody2D)       origem = pés do gato (y local 0 = chão)
├── CollisionShape2D           RectangleShape2D 48×64, position (0,-32)   [resource_local_to_scene = true]
├── Visual (Node2D)            tudo que é desenho; recebe rotação/tint/piscar
│   ├── Body (ColorRect)       laranja
│   ├── EarL / EarR (Polygon2D)
│   └── Skates (ColorRect)
└── ItemIndicator (Node2D)     posição (0,-80); filhos criados via ItemData.build_icon()
```

### 2.3 `scenes/obstacle.tscn` — `Obstacle` (Area2D, `obstacle.gd`, layer hazards, mask player)
```
Obstacle (Area2D)   @export var type: ObstacleType
├── CollisionShape2D   (shape configurado em _ready conforme o tipo)
└── Visual (Node2D)    ColorRects montados em _ready conforme o tipo
```
Uma única cena para os 3 tipos — o enum define cor, tamanho, posição Y e se é letal.

### 2.4 `scenes/chest.tscn` — `Chest` (Area2D, `chest.gd`, layer hazards, mask player)
```
Chest (Area2D)
├── CollisionShape2D (Rect 40×32)
├── Base (ColorRect amarelo) / Lid (ColorRect marrom)
└── Mark (Label "?")
```

### 2.5 UI (`scenes/ui/`)
| Cena | Raiz | Script | Conteúdo |
|---|---|---|---|
| `start_overlay.tscn` | Control (full rect) | `start_overlay.gd`* | ColorRect escuro, VBox com título, 3 Labels, Label do modo (F2), Button "Jogar" |
| `hud.tscn` | Control (full rect, mouse_filter IGNORE) | `hud.gd` | Label distância + ProgressBar, Label pontos, HBox item (ícone + nome) |
| `chest_popup.tscn` | Control (full rect) | `chest_popup.gd` | `Dim` (ColorRect preto α .55), Label título, HBoxContainer com 3 `Card` (PanelContainer montado por código) |
| `game_over.tscn` | Control (full rect) | `game_over.gd` | ColorRect escuro, Label título, Label resumo (monoespaçado), Button "Jogar Novamente" |

\* `scripts/ui/start_overlay.gd` não estava na estrutura pedida; é adicionado por ser necessário para o botão "Jogar" e o F2.

---

## 3. Scripts e responsabilidades

### 3.1 `scripts/item_data.gd` — `class_name ItemData` (RefCounted, só estático)
```gdscript
enum Id { NONE, BOX, FEATHER, YARN }
const CATALOG := {
    Id.BOX:     {name="Caixa de Papelão", plus="Absorve 1 batida",      minus="Pulo 15% mais baixo",   color=Color("#A0703C")},
    Id.FEATHER: {name="Pena",             plus="Gravidade -30%",        minus="Demora a cair",         color=Color("#F2F2F2")},
    Id.YARN:    {name="Novelo de Lã",     plus="Pontos x2",             minus="Pista 15% mais rápida", color=Color("#FF8FB1")},
}
static func jump_mult(id) -> float      # BOX: sqrt(0.85), senão 1.0
static func gravity_mult(id) -> float   # FEATHER: 0.7
static func speed_mult(id) -> float     # YARN: 1.15
static func score_mult(id) -> float     # YARN: 2.0
static func build_icon(id, size: float) -> Node2D   # ícone geométrico reutilizado no HUD, carta e indicador
```
Fonte única de verdade para números de itens.

### 3.2 `scripts/main.gd` — orquestrador e máquina de estados
```gdscript
enum GameState { START, RUNNING, TACTICAL_FREEZE, RESUMED, GAME_OVER }
signal state_changed(new_state: GameState)
signal item_changed(item_id: ItemData.Id)

const PX_PER_METER := 50.0
const GOAL_M := 500.0
const BASE_SPEED := 360.0
const MAX_SPEED := 480.0
const GRACE_DURATION := 0.5        # segundos reais
const GRACE_START_SCALE := 0.3

var state: GameState
var distance_px := 0.0
var score := 0.0
var active_item := ItemData.Id.NONE
var freeze_mode_enabled := true     # F2: Pausa / Sem Pausa
var stats := {}                     # ver §6
```
Responsabilidades:
- `_physics_process(delta)`: só age em `RUNNING`/`RESUMED`; calcula `current_speed`, soma distância/pontos, checa vitória.
- `get_current_speed() -> float` (lido por Spawner e Hazards).
- `_set_state(s)`: **único** ponto que muda `state`, `get_tree().paused` e emite `state_changed`.
- Handlers: `_on_start_pressed`, `_on_chest_collected`, `_on_item_chosen`, `_on_player_died`, `_on_restart_pressed`.
- `_start_grace()`: `Engine.time_scale = 0.3`, `create_tween().set_ignore_time_scale(true)` → `time_scale` 1.0 em 0,5 s; ao terminar → `RUNNING`.
- Restart: `Engine.time_scale = 1.0`, `get_tree().paused = false`, `get_tree().reload_current_scene()`.

### 3.3 `scripts/player.gd` — `class_name Player` (CharacterBody2D)
```gdscript
signal died(obstacle_name: String)
signal shield_consumed
signal slipped

const GRAVITY := 2400.0
const JUMP_VELOCITY := -900.0
const COYOTE_TIME := 0.08
const JUMP_BUFFER := 0.12
const SLIP_DURATION := 1.0

var item := ItemData.Id.NONE
var invulnerable_until := 0.0     # em Time.get_ticks_msec() → tempo real
var slip_time_left := 0.0
var is_crouching := false
var _touch_crouch := false        # segurando metade inferior
```
- `_physics_process`: gravidade (× `gravity_mult`, ×2 se agachado no ar), pulo com coyote/buffer, agachar (troca `shape.size` entre 48×64 e 48×32 e `position.y` entre −32 e −16), `move_and_slide()`. X travado em 200 (velocity.x = 0).
- `_unhandled_input`: `InputEventMouseButton`/`InputEventScreenTouch` → metade de cima = pedido de pulo; metade de baixo pressionado/solto = `_touch_crouch`.
- `set_item(id)`: atualiza indicador com animação de "pop".
- `hit_by(obstacle)` (chamado pelo obstáculo):
  - não letal (poça) → `slip_time_left = 1.0`, `slipped.emit()`.
  - letal + invulnerável → ignora.
  - letal + BOX → `item = NONE`, invulnerável 0,6 s, `shield_consumed.emit()`.
  - letal → `died.emit(obstacle.display_name)`.
- `set_invulnerable(seconds)` → pisca o `Visual` (modulate.a alternando).
- `get_slip_speed_mult() -> float` = `1.0 + 0.25 * (slip_time_left / 1.0)`.

### 3.4 `scripts/obstacle.gd` (Area2D)
```gdscript
enum ObstacleType { HYDRANT, BARRIER, PUDDLE }
@export var type: ObstacleType
var is_lethal: bool
var display_name: String
var speed_provider: Callable      # injetado pelo Spawner → main.get_current_speed
```
- `_ready()`: monta visual + shape conforme a tabela do GDD §6.
- `_physics_process(delta)`: `position.x -= speed_provider.call() * delta`; `queue_free()` se `x < -200`.
- `body_entered(body)`: `if body is Player: body.hit_by(self)`; poça desativa o próprio monitoramento após o primeiro contato.

### 3.5 `scripts/chest.gd` (Area2D)
```gdscript
signal collected
```
- Move igual ao obstáculo; `body_entered` → `set_deferred("monitoring", false)`, `collected.emit()`, `queue_free()`.
- Bob vertical leve (±4 px, senoide) para chamar atenção.

### 3.6 `scripts/spawner.gd` (Node)
```gdscript
signal chest_collected
@export var obstacle_scene: PackedScene
@export var chest_scene: PackedScene
var main: Node                    # injetado
var _next_obstacle_at_px := 900.0
var _next_chest_at_px := 3000.0+   # 60–80 m
var _safe_until_px := 0.0         # zona segura após baú
```
- Spawn **por distância percorrida** (não por tempo) → pausas e câmera lenta não distorcem o ritmo.
- Gap entre obstáculos: `randf_range(380, 650) × (speed/360)` px.
- Pesos: Hidrante 40%, Barreira 35%, Poça 25%; nunca 3 iguais seguidos.
- Spawna em `x = 1380` (fora da tela). Se o próximo obstáculo letal cairia dentro da zona segura (450 px após um baú), é empurrado para depois dela.
- Conecta `chest.collected` → re-emite `chest_collected`.

### 3.7 `scripts/ui/chest_popup.gd` (Control, **PROCESS_MODE_WHEN_PAUSED**)
```gdscript
signal item_chosen(item_id: ItemData.Id, decision_ms: int)
const INPUT_LOCK := 0.25
```
- `open(current_item)`: embaralha os 3 ids, monta cartas, mostra com fade do `Dim` (Tween com `TWEEN_PAUSE_PROCESS`), registra `_opened_at = Time.get_ticks_msec()`.
- Escolha por `gui_input` da carta (clique/toque) ou ações `pick_1..3` em `_unhandled_input`; bloqueada nos primeiros 0,25 s.
- Ao escolher: `item_chosen.emit(id, Time.get_ticks_msec() - _opened_at)`, `hide()`.

### 3.8 `scripts/ui/hud.gd`, `game_over.gd`, `start_overlay.gd`
- `hud.gd`: `update_values(distance_m, goal_m, score)`, `set_item(id)`.
- `game_over.gd`: `signal restart_pressed`; `show_result(won: bool, cause: String, stats: Dictionary)` → formata resumo.
- `start_overlay.gd`: `signal start_pressed`; `signal mode_toggled(enabled)`; F2 alterna texto do modo.

---

## 4. Mapa de sinais

| Emissor | Sinal | Receptor | Efeito |
|---|---|---|---|
| StartOverlay | `start_pressed` | Main | `START → RUNNING` |
| StartOverlay | `mode_toggled(bool)` | Main | `freeze_mode_enabled` |
| Chest → Spawner | `collected` → `chest_collected` | Main | `RUNNING/RESUMED → TACTICAL_FREEZE` (ou item aleatório no modo Sem Pausa) |
| ChestPopup | `item_chosen(id, ms)` | Main | equipa item, registra stats, `→ RESUMED` |
| Player | `died(name)` | Main | `→ GAME_OVER` (derrota) |
| Player | `shield_consumed` | Main | item = NONE, stats |
| Player | `slipped` | Main | stats |
| Main | `state_changed(s)` | HUD / Player | Player limpa buffer de pulo ao sair do freeze |
| Main | `item_changed(id)` | HUD, Player | atualiza ícone e modificadores |
| GameOver | `restart_pressed` | Main | reload da cena |

Sinais conectados no `_ready()` do `main.gd` (explícito, fácil de ler), não no editor.

---

## 5. Gerenciamento de pausa (`process_mode`)

| Nó | process_mode | Motivo |
|---|---|---|
| `Main` | `ALWAYS` | Recebe sinais e roda tween de grace mesmo pausado |
| `World` (e filhos por herança) | `PAUSABLE` | Congela física, spawner, obstáculos, jogador |
| `UI` (CanvasLayer) | `ALWAYS` | Pai neutro para as telas |
| `HUD` | `PAUSABLE` | Fica estático durante o freeze (mostra a foto do momento) |
| `ChestPopup` | `WHEN_PAUSED` | Só processa input/tweens durante o congelamento |
| `StartOverlay`, `GameOver` | `ALWAYS` | Funcionam com a árvore pausada |

Regras:
1. **Só `main.gd::_set_state` altera `get_tree().paused`.**
2. `START`, `TACTICAL_FREEZE`, `GAME_OVER` → `paused = true`; `RUNNING`, `RESUMED` → `false`.
3. Tweens criados durante pausa usam `set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)`; o tween de grace usa `set_ignore_time_scale(true)`.
4. `Engine.time_scale` é global e sobrevive ao `reload_current_scene()` → resetado em `_ready()` de Main e no restart.
5. Tempos de métrica usam `Time.get_ticks_msec()` (relógio real, imune a pausa e time_scale).
6. Colisão no mesmo frame do baú + obstáculo: Main ignora `died` se `state != RUNNING`; baú tem prioridade.
7. Ao sair do `TACTICAL_FREEZE`, Player descarta buffer de pulo e o estado atual de `Input.is_action_pressed("crouch")` é relido normalmente (o jogador pode estar segurando agachar ao voltar — comportamento intencional).

---

## 6. Estatísticas da sessão (`main.stats`)
```gdscript
{
  "mode": "Pausa" | "Sem Pausa",
  "result": "VITÓRIA" | "DERROTA",
  "cause": String,
  "distance_m": float,
  "score": int,
  "run_time_s": float,              # tempo real em RUNNING/RESUMED
  "chests_opened": int,
  "decision_times_ms": Array[int],  # → média, min, max
  "items_chosen": Array[String],
  "shields_used": int,
  "slips": int,
}
```
Saída extra no console (CSV de uma linha):
`PLAYTEST;mode;result;cause;distance;score;run_time;chests;avg_ms;min_ms;max_ms;items;shields;slips`

---

## 7. Convenções
- Constantes de gameplay em `UPPER_SNAKE` no topo de cada script, com o valor do GDD.
- Tipagem estática em GDScript sempre que possível.
- Nenhum autoload (Main é o único orquestrador; protótipo pequeno).
- Comentários só onde a intenção não é óbvia (ex.: por que `ignore_time_scale`).
