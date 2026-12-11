# DeciBel Tycoon — Godot 4

Puerto a Godot 4 (GDScript) del prototipo HTML/Three.js original: un
taller 3D en primera persona en el que generas energía con una dinamo,
la inviertes en mejoras y piezas, y diseñas/fabricas altavoces en una
mesa de diseño.

## Cómo abrirlo

1. Instala Godot 4.3+ (motor "Godot Engine", no "Godot Engine (.NET)").
2. `Importar` → selecciona la carpeta del repo (lee `project.godot`).
3. Pulsa ▶ (F5). La escena principal es `scenes/main.tscn`.

Controles: joystick (mitad izquierda de la pantalla) o WASD/flechas
para andar; arrastrar en la mitad derecha (o el ratón) para mirar;
tocar/clicar para interactuar. Doble toque en el joystick, o mantener
Shift, para correr.

## Crear la aplicación

Presets de exportación (Web, Android, Windows, Linux, macOS) ya incluidos: ver `docs/EXPORTAR.md`.

## Estructura

- `scripts/game_state.gd` — **Autoload `GameState`**: toda la economía
  del juego (piezas, mejoras, editor de cajas, modelos fabricados,
  guardado). Puerto 1:1 del objeto `GameLogic` del HTML original — las
  mismas tablas de datos y las mismas fórmulas, sin ninguna referencia
  a render.
- `scripts/input_state.gd` — **Autoload `InputState`**: lee
  touch/ratón en bruto y separa la pantalla en zona de joystick
  (izquierda) y zona de mirar/tocar (derecha), tal como hacía el
  `canvasWrap` del prototipo.
- `scripts/world_data.gd` — constantes de geometría compartidas
  (dimensiones de la sala, patio, puerta, waypoints) entre la
  construcción del mundo y el límite de movimiento del jugador.
- `scripts/world_builder.gd` — construye el taller, el patio y las
  tres estaciones (dinamo, estantería de mejoras, mesa de diseño) con
  primitivas, igual que hacía la sección "ESCENA 3D" del HTML con
  Three.js. Cada objeto tocable se registra como un `Interactable`.
- `scripts/interactable.gd` — nodo `Area3D` con un `type` (equivalente
  a `userData.type` en el original): `click_station`, `upgrade`,
  `editor_station` o `waypoint`.
- `scripts/player.gd` — `CharacterBody3D` en primera persona:
  aceleración/fricción suaves, sprint, head-bob, teletransporte entre
  waypoints y raycast de mira contextual.
- `scripts/main.gd` — conecta Player, WorldBuilder y UI, traduciendo
  cada `Interactable.interact_type` en una llamada a `GameState` o a
  `UI.open_sheet(...)`, igual que `handleTap()` en el original.
- `scripts/ui.gd` — HUD, hint, joystick visual, crosshair/prompt,
  toast y las dos "sheets" (banco de trabajo y mesa de diseño),
  construidas por código y sincronizadas con `GameState`.

## Decisiones de porte (qué se simplificó)

El HTML original incluía mucho decorado puramente cosmético (radios
viejas apiladas, cables sueltos aleatorios, cartel de neón con forma
de cono, etc.). Para mantener el porte manejable se conservó toda la
**estructura jugable** 1:1 (sala, puerta, patio, las tres estaciones
interactivas, waypoints, mejoras, editor de cajas, guardado/carga,
producción offline) y una selección representativa del decorado
(pegboard de herramientas, furgoneta, farola, estanterías con piezas,
mesa de diseño con planos). Si quieres que añada el resto del
decorado procedural (radios, cables aleatorios, etc.) dímelo y lo
porto también siguiendo el mismo patrón de `world_builder.gd`.

El guardado usa `user://decibel_tycoon_save.json` (equivalente al
`localStorage` del navegador).
