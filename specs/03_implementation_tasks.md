# 03 — Tarefas de Implementação

Ordem sequencial. Cada bloco termina com um **✔ Critério** verificável rodando o projeto (F5). Referências: GDD = `01_game_design_spec.md`, ARQ = `02_technical_architecture.md`.

## Bloco A — Projeto base
- [x] A1. Criar `project.godot` (Godot 4.3+, 1280×720, `canvas_items`/`keep`, `gl_compatibility`, main scene) — ARQ §1
- [x] A2. Declarar Input Map: `jump`, `crouch`, `pick_1..3`, `confirm`, `toggle_mode` — ARQ §1.1
- [x] A3. Nomear camadas de física 2D (`world`, `player`, `hazards`)
- [x] A4. Criar pastas `scenes/`, `scenes/ui/`, `scripts/`, `scripts/ui/`
- ✔ Projeto abre no editor sem erros.

## Bloco B — Dados de itens
- [x] B1. `scripts/item_data.gd`: enum `Id`, `CATALOG`, multiplicadores — GDD §8, ARQ §3.1
- [x] B2. `ItemData.build_icon(id, size)`: quadrado c/ X, losango, círculo de 16 lados
- ✔ Script compila (sem erros no painel).

## Bloco C — Cena principal e mundo estático
- [x] C1. `scenes/main.tscn` com a árvore de ARQ §2.1 (Sky, Ground com colisão, contêiner Hazards, nó UI)
- [x] C2. Configurar `process_mode` de cada nó conforme ARQ §5
- [x] C3. `scripts/main.gd` com `GameState`, `_set_state()`, reset de `Engine.time_scale`; começar direto em `RUNNING` (temporário)
- ✔ F5 mostra céu + chão.

## Bloco D — Jogador
- [x] D1. `scenes/player.tscn` (CharacterBody2D, shape local-to-scene, visual geométrico) — ARQ §2.2
- [x] D2. Gravidade + pulo com coyote time e buffer — GDD §2–3
- [x] D3. Agachar: troca hitbox 48×64 ↔ 48×32 ancorada no chão; queda rápida no ar
- [x] D4. Toque/mouse em `_unhandled_input` (metade de cima pula, segurar embaixo agacha)
- [x] D5. Instanciar em Main (x=200)
- ✔ Gato pula (~168 px) e agacha com teclado e mouse; visual acompanha a hitbox.

## Bloco E — Rolagem, distância e pontos
- [x] E1. Em `main.gd`: `get_current_speed()` com rampa 360→480 px/s — GDD §5
- [x] E2. Acumular `distance_px`/`score`; vitória em 500 m (por ora só `print`)
- [x] E3. `SpeedLines` rolando para dar sensação de movimento
- ✔ Linhas rolam; console mostra distância subindo.

## Bloco F — Obstáculos e spawner
- [x] F1. `scenes/obstacle.tscn` + `scripts/obstacle.gd` com os 3 tipos (cor, tamanho, Y, letal) — GDD §6, ARQ §3.4
- [x] F2. `scripts/spawner.gd`: spawn por distância, gaps, pesos, "nunca 3 iguais" — ARQ §3.6
- [x] F3. `Player.hit_by()`: letal → `died`; poça → derrapagem 1 s (velocidade +25% decaindo, sem agachar, inclinação + tint azul)
- [x] F4. Main: `died` → `GAME_OVER` (temporário: `print` + pausa)
- ✔ Hidrante exige pulo, barreira exige agachar (pular também bate), poça só atrapalha.

## Bloco G — Baú e congelamento tático (núcleo da hipótese)
- [x] G1. `scenes/chest.tscn` + `scripts/chest.gd` (visual, bob, `collected`) — GDD §7
- [x] G2. Spawner: baú a cada 100 ± 20 m, primeiro entre 60–80 m, altura 24 ou 140 px, zona segura de 450 px
- [x] G3. `scenes/ui/chest_popup.tscn` + `scripts/ui/chest_popup.gd` (`WHEN_PAUSED`, dim com fade, 3 cartas embaralhadas, layout GDD §8.1, hover, etiqueta "EQUIPADO")
- [x] G4. Escolha por clique/toque e teclas 1–3; trava de input de 0,25 s; emitir `item_chosen(id, decision_ms)`
- [x] G5. Main: `chest_collected` → `TACTICAL_FREEZE` (`paused = true`, abrir popup)
- [x] G6. Ignorar `died` fora de `RUNNING` (baú + obstáculo no mesmo frame) — ARQ §5.6
- ✔ Tocar o baú congela tudo (gato no ar fica no ar), popup responde só após 0,25 s.

## Bloco H — Retomada suave e efeitos dos itens
- [x] H1. Main: `item_chosen` → equipar, `RESUMED`, tween de `time_scale` 0,3→1,0 em 0,5 s reais (`ignore_time_scale`), invulnerabilidade, volta a `RUNNING`
- [x] H2. Player: aplicar `jump_mult`, `gravity_mult`; Main: `speed_mult`, `score_mult`
- [x] H3. Escudo: absorve 1 letal → item NONE + 0,6 s invulnerável piscando + `shield_consumed`
- [x] H4. `ItemIndicator` acima do gato com animação de "pop"; limpa ao perder o escudo
- [x] H5. Player descarta buffer de pulo ao sair do freeze
- ✔ Cada item muda o comportamento de forma perceptível; retorno do popup é em câmera lenta sem morte instantânea.

## Bloco I — HUD
- [x] I1. `scenes/ui/hud.tscn` + `scripts/ui/hud.gd`: `120m / 500m` + barra, pontos, ícone/nome do item — GDD §11.2
- [x] I2. Conectar `item_changed` e atualização por frame
- ✔ HUD reflete distância, pontos (dobrando com Novelo) e item ativo; não intercepta toques (mouse_filter IGNORE).

## Bloco J — Tela inicial
- [x] J1. `scenes/ui/start_overlay.tscn` + `scripts/ui/start_overlay.gd`: 3 linhas, botão Jogar, `Enter` — GDD §11.1
- [x] J2. Main inicia em `START` (pausado); `start_pressed` → `RUNNING`
- [x] J3. (Opcional) F2 alterna Modo Baú Pausa / Sem Pausa; modo Sem Pausa equipa item aleatório sem congelar — GDD §12
- ✔ Jogo abre na tela inicial; Jogar começa a corrida.

## Bloco K — Game Over / Vitória e métricas
- [x] K1. Main: coletar `stats` (ARQ §6) — tempo real de corrida, tempos de decisão, itens, escudos, derrapagens
- [x] K2. `scenes/ui/game_over.tscn` + `scripts/ui/game_over.gd`: título vitória/derrota, resumo, Jogar Novamente / `Enter` — GDD §11.4
- [x] K3. `print` da linha `PLAYTEST;...` no console
- [x] K4. Restart: reset `time_scale`, `paused = false`, `reload_current_scene()`
- ✔ Morrer e vencer mostram resumo correto; replay começa limpo (sem câmera lenta residual).

## Bloco L — Verificação final (playtest interno)
- [ ] L1. Rodada completa até 500 m com cada item ao menos uma vez
- [ ] L2. Testar entrada só por mouse (simulando toque) do início ao fim
- [ ] L3. Casos de borda: pegar baú no meio do pulo; baú alto (140 px); segurar agachar durante o popup; spam de teclas 1–3 ao abrir; morrer exatamente em 500 m
- [x] L4. Conferir que nenhum asset externo foi usado (apenas ColorRect/Polygon2D/Label)
- [x] L5. Revisar valores de tuning contra o GDD e anotar desvios no fim deste arquivo

## Desvios / notas de implementação
- Testado no **Godot 4.6.3** (compatível com 4.3+). Import headless sem erros nem warnings.
- Testes de fumaça headless (bot): vitória a 500 m com 4 congelamentos, trava de 0,25 s, rampa de `time_scale` 0,3→1,0, Novelo dobrando pontos, escudo absorvendo 1 batida, morte sem escudo, reload limpo (`START`, `paused`, `time_scale = 1`). **L1–L3 continuam pendentes de playtest humano** (sensação, toque real, casos de borda).
- `scripts/ui/start_overlay.gd` adicionado (não estava na estrutura pedida).
- Scripts de UI têm `class_name` (`GameHUD`, `ChestPopup`, `StartOverlay`, `GameOverScreen`) e `Main`/`Spawner` também — tipagem estática entre cenas.
- Input Map declarado no `project.godot` **e** com fallback em `main.gd::_ensure_input_map()`.
- Hitbox da Barreira vai do vão (46 px) até o topo da tela (cordas incluídas): com a Pena (~241 px de pulo) daria para pular por cima de uma barreira de 150 px.
- Hitbox do Hidrante é 34×52 (visual 40×60) — perdoa raspões.
- Spawner adiciona +300 px de folga quando uma Barreira vem logo após uma Poça (derrapagem desabilita agachar por 1 s).
- Modo F2 fica em `static var` para sobreviver ao "Jogar Novamente".
- Invulnerabilidade é medida em tempo real (`Time.get_ticks_msec`), para cobrir a câmera lenta por inteiro.
