# 01 — Game Design Spec: "Gatinho de Patins" (protótipo low-fi)

## 0. Hipótese em teste
> Em um autorunner 2D horizontal calmo e fluido, **congelar a tela ao coletar um baú** para abrir um pop-up de escolha tática gera **sensação de alívio e controle estratégico**, ou **quebra a fluidez** da corrida?

Tudo neste protótipo existe para responder essa pergunta. Qualquer coisa que não ajude a observar (ou medir) essa sensação fica fora do escopo.

**Fora de escopo:** arte final, áudio, assets externos, menus de opções, save/load, múltiplas fases, balanceamento fino.

**Linguagem visual:** apenas `ColorRect`, `Polygon2D` e `Label`. Cada elemento tem **uma cor exclusiva** para leitura imediata.

---

## 1. Visão geral
- Gênero: autorunner 2D horizontal, ritmo calmo.
- Resolução de referência: **1280×720**, stretch `canvas_items`, aspect `keep`.
- O gatinho (jogador) fica **fixo em X = 200 px**. O mundo (obstáculos, baús) se move da direita para a esquerda.
- Chão em **Y = 600 px** (faixa cinza escura de 600 a 720).
- Uma sessão completa dura ~70–90 s.

### 1.1 Unidades
- **1 metro = 50 px** de deslocamento do mundo.
- **Meta da fase: 500 m** (= 25.000 px).

---

## 2. Controles

| Ação | Teclado | Mouse / Toque |
|---|---|---|
| Pular | `Espaço`, `Seta Cima`, `W` | Clique/toque na **metade superior** da tela |
| Agachar / Deslizar (segurar) | `Seta Baixo`, `S` | **Segurar** na metade inferior da tela |
| Escolher carta (pop-up) | `1`, `2`, `3` | Clique/toque direto na carta |
| Iniciar / Jogar novamente | `Enter` | Botão na tela |

**Restrições:**
- Não existe frear nem andar para trás.
- Pulo só a partir do chão (sem pulo duplo). Há **coyote time de 0,08 s** e **buffer de pulo de 0,12 s** para o controle parecer responsivo.
- Agachar no ar: acelera a queda (gravidade ×2) — ajuda a corrigir pulos com a Pena.
- Ao soltar o agachar, o jogador volta a ficar de pé (se não houver teto — não há tetos no protótipo).

---

## 3. Jogador (gatinho)
| Propriedade | Valor |
|---|---|
| Forma | `ColorRect` laranja `#F2994A` (corpo) + `Polygon2D` 2 orelhas triangulares + faixa cinza nos pés (patins) |
| Tamanho em pé | 48 × 64 px |
| Tamanho agachado | 48 × 32 px (hitbox **reduzida pela metade** na vertical, ancorada no chão) |
| Gravidade base | 2400 px/s² |
| Impulso de pulo base | −900 px/s → altura máx. ≈ 168 px, tempo no ar ≈ 0,75 s |
| Indicador de item ativo | Pequeno ícone geométrico do item flutuando 16 px acima da cabeça |

---

## 4. Estados do jogo (loop central)

```
 START ──(Jogar)──▶ RUNNING ──(toca baú)──▶ TACTICAL_FREEZE ──(escolhe carta)──▶ RESUMED ──(0,5 s)──▶ RUNNING
                       │  ▲                                                                   │
                       │  └───────────────────────────────────────────────────────────────────┘
                       └──(colisão letal sem escudo  |  distância ≥ 500 m)──▶ GAME_OVER ──(Jogar Novamente)──▶ START
```

| Estado | O que acontece | Pausa |
|---|---|---|
| `START` | Overlay inicial com 3 linhas de instrução + botão **Jogar**. Mundo visível porém parado. | Árvore pausada |
| `RUNNING` (Fluxo Contínuo) | Pista rola, spawner gera obstáculos/baús, distância e pontos sobem. | Não |
| `TACTICAL_FREEZE` (Coleta e Congelamento) | Ao tocar um baú: `get_tree().paused = true`, fundo escurece (preto 55% de opacidade, fade de 0,15 s), pop-up central com 3 cartas. Cronômetro de decisão começa. | **Sim** |
| `RESUMED` (Retomada Suave) | Pop-up fecha, item é equipado, jogo despausa em **câmera lenta**: `Engine.time_scale` vai de 0,3 → 1,0 em **0,5 s reais**. Jogador fica **invulnerável** durante esse período (piscando). Indicador do item aparece sobre o gatinho com um "pop" de escala. | Não |
| `GAME_OVER` | Mundo para. Tela de Vitória ou Derrota + Resumo da Sessão + **Jogar Novamente**. | Árvore pausada |

**Proteções contra punição injusta no congelamento:**
1. **Trava de input de 0,25 s** ao abrir o pop-up (cartas aparecem, mas não aceitam clique/tecla) — evita escolha acidental com o mesmo toque/tecla que vinha sendo usado para pular.
2. **Zona segura**: o spawner nunca coloca obstáculo letal a menos de **450 px** depois de um baú.
3. Câmera lenta + invulnerabilidade no `RESUMED`.
4. O estado de pulo/agachamento do jogador é **preservado** durante a pausa (se estava no ar, continua no ar na mesma posição).

---

## 5. Velocidade e progressão
| Parâmetro | Valor |
|---|---|
| Velocidade inicial da pista | 360 px/s (7,2 m/s) |
| Velocidade em 500 m | 480 px/s (rampa linear com a distância) |
| Modificador do Novelo | ×1,15 sobre a velocidade atual |
| Derrapagem da poça | +25% de velocidade, decaindo linearmente a 0 em 1 s |

Velocidade final = `base(distância) × mod_item × mod_derrapagem`.

---

## 6. Catálogo de obstáculos

| Obstáculo | Cor | Forma / Tamanho | Posição | Como passar | Ao colidir |
|---|---|---|---|---|---|
| **Hidrante** | Vermelho `#EB5757` | `ColorRect` 40×56 + "tampa" 52×10 | Apoiado no chão | **Pular** | **Letal** (ou consome escudo) |
| **Barreira Suspensa** | Roxo `#9B51E0` | `ColorRect` 64×150, com 2 "cordas" finas até o topo da tela | Base a **44 px acima do chão** (de pé = 64 px bate; agachado = 32 px passa). Topo a 194 px — pulando também bate | **Agachar/deslizar** | **Letal** (ou consome escudo) |
| **Poça d'Água** | Azul `#2D9CDB` | `ColorRect` achatado 120×8 | Rente ao chão | Pular por cima (opcional) | **Não letal.** Derrapagem por **1 s**: velocidade +25% decaindo, **agachar desabilitado** e gatinho inclinado 15° e tingido de azul |

- Escudo **não** é consumido pela poça.
- Durante a invulnerabilidade (RESUMED ou 0,6 s após perder o escudo), colisões letais são ignoradas.

---

## 7. Baú
| Propriedade | Valor |
|---|---|
| Visual | `ColorRect` amarelo `#F2C94C` 40×32 + faixa marrom (tampa) + `Label` "?" |
| Posição | Flutua a 24 px do chão (pego correndo normalmente) ou a 140 px (exige pulo) — 50/50 |
| Frequência | Um baú a cada **100 m ± 20 m** (≈ 4 baús por sessão) |
| Ao tocar | Desaparece e dispara `TACTICAL_FREEZE` |
| Primeiro baú | Garantido entre 60–80 m para que todo playtester veja o pop-up cedo |

---

## 8. Catálogo de itens (1 ativo por vez)

Regras gerais:
- O jogador começa **sem item**.
- Escolher um novo item **substitui** o atual (o anterior é descartado).
- Itens **duram até serem substituídos** (exceção: o escudo some ao absorver uma colisão).
- O pop-up sempre mostra as **3 cartas**, em **ordem embaralhada** a cada baú (testa se o jogador lê ou clica no automático).
- Se o item já está equipado, a carta mostra a etiqueta "EQUIPADO" (ainda pode ser escolhida — renova o escudo, por exemplo).

| # | Item | Ícone geométrico | Vantagem (+) | Consequência (−) | Implementação |
|---|---|---|---|---|---|
| 1 | **Caixa de Papelão** (Escudo) | Quadrado marrom `#A0703C` com "X" de fita | Absorve **1 colisão letal** | Pulo **15% mais baixo** enquanto equipada | `jump_velocity × √0,85` (≈ ×0,922 → altura ≈ 143 px, ainda supera o hidrante) |
| 2 | **Pena** (Salto Flutuante) | Losango alongado branco `#F2F2F2` | Gravidade **−30%** → saltos mais longos e altos | Demora mais para voltar ao chão (exige antecipação; altura ≈ 240 px, ar ≈ 1,07 s) | `gravity × 0,7` |
| 3 | **Novelo de Lã** (Ritmo Acelerado) | Círculo rosa `#FF8FB1` (Polygon2D de 16 lados) | **Pontos ×2** por distância | Velocidade da pista **+15%** | `score_mult = 2`, `speed_mult = 1,15` |

### 8.1 Layout da carta
```
┌─────────────────────┐
│ [1]          EQUIPADO│  ← tecla de atalho / etiqueta opcional
│        ◆ ícone       │
│   Caixa de Papelão   │  ← nome
│ + Absorve 1 batida   │  ← verde #27AE60
│ − Pulo 15% mais baixo│  ← vermelho #EB5757
└─────────────────────┘
```
Carta: 260×320 px, fundo `#FFFFFF`, borda 3 px cinza; **hover/foco** = borda amarela e escala 1,05.

---

## 9. Pontuação
- **1 ponto por metro** percorrido (×2 com Novelo).
- **+0 pontos** por baú (o baú vale pela escolha, não por pontos — mantém a hipótese isolada).
- Vitória não dá bônus.

---

## 10. Vitória e derrota
| Condição | Resultado |
|---|---|
| Distância ≥ 500 m | **VITÓRIA** — "Você chegou! 🏁" (texto, sem emoji se a fonte não suportar) |
| Colisão com Hidrante/Barreira sem escudo e sem invulnerabilidade | **DERROTA** — "Ops! Bateu no(a) <obstáculo>" |

---

## 11. Telas / UI

### 11.1 Tela Inicial (`start_overlay`)
Fundo escurecido + 3 linhas:
1. **Objetivo:** "Patine até 500 m sem bater."
2. **Comandos:** "Pular: Espaço/W/↑ ou toque em cima • Agachar: S/↓ ou segure embaixo."
3. **Baús:** "Baús amarelos pausam o jogo: escolha 1 item — todo item tem um lado bom e um ruim."

Botão **Jogar** (também `Enter`).

### 11.2 HUD (canto superior)
- Esquerda: `120m / 500m` + barra de progresso fina.
- Centro: `Pontos: 240`.
- Direita: ícone + nome do item ativo (ou "Sem item").

### 11.3 Pop-up do Baú
- Escurecimento de fundo (preto 55%).
- Título: "Escolha um item (1, 2 ou 3)".
- 3 cartas lado a lado (§8.1).
- Sem botão de "pular escolha" — escolher é obrigatório (parte da hipótese).

### 11.4 Game Over / Vitória
- Título do resultado (verde para vitória, vermelho para derrota).
- **Resumo da Sessão** (para anotações de playtest):
  - Resultado e causa (obstáculo que matou, se houver)
  - Distância atingida (m) e pontos
  - Tempo total de corrida (s, tempo real excluindo pausas)
  - Baús abertos
  - **Tempo médio de decisão no pop-up** (s, 2 casas) + menor e maior
  - Itens escolhidos, em ordem (ex.: `Pena → Caixa → Caixa → Novelo`)
  - Escudos consumidos / derrapagens sofridas
- Botão **Jogar Novamente** (também `Enter`).
- O mesmo resumo é impresso no console (`print`) em formato de linha única para copiar/colar numa planilha.

---

## 12. Ferramenta de playtest (opcional, recomendada)
Para comparar a hipótese com um controle, a tela inicial tem um alternador **[F2] Modo Baú: Pausa / Sem Pausa**:
- **Pausa** (padrão): comportamento descrito acima.
- **Sem Pausa**: ao tocar o baú, um item aleatório é equipado instantaneamente, sem congelamento (grupo de controle).
O modo ativo aparece no resumo da sessão.

> Esta é uma sugestão minha além do pedido original — pode ser cortada sem afetar o resto.
