extends CanvasLayer
const Icons := preload("res://scripts/icons.gd")
## UI — puerto de toda la capa DOM del prototipo (HUD, hint, joystick,
## crosshair/prompt, toast, y las dos "sheets": banco de trabajo y
## mesa de diseño). Construida por código, igual que GameLogic: lee
## GameState y reacciona a sus señales, y traduce los taps de
## InputState sobre el joystick visual.

## Estilo: todo sale de ui_theme.gd (paleta, fuente, escalas, Theme).
const UITheme := preload("res://scripts/ui_theme.gd")
const FS_DISPLAY := UITheme.FS_DISPLAY
const FS_VALUE := UITheme.FS_VALUE
const FS_TITLE := UITheme.FS_TITLE
const FS_SUBTITLE := UITheme.FS_SUBTITLE
const FS_ITEM := UITheme.FS_ITEM
const FS_BODY := UITheme.FS_BODY
const FS_LABEL := UITheme.FS_LABEL
const FS_SMALL := UITheme.FS_SMALL
const FS_CAPTION := UITheme.FS_CAPTION
const ICON_SM := UITheme.ICON_SM
const ICON_MD := UITheme.ICON_MD
const GAP_SM := UITheme.GAP_SM
const GAP_MD := UITheme.GAP_MD
const GAP_LG := UITheme.GAP_LG
const TEXT := UITheme.TEXT
const TEXT_HINT := UITheme.TEXT_HINT
const ACCENT := UITheme.WATTS
const ACCENT2 := UITheme.REP
const GOOD := UITheme.GOOD
const BAD := UITheme.BAD
const MUTED := UITheme.TEXT_MUTED
const PANEL := UITheme.PANEL
const PANEL2 := UITheme.PANEL2

var box_type := "sellada"
var material := "carton"
var driver_size_id := "2"
var driver_count := 1
var last_stats := {"spl": 0, "bass": 0, "pure": 0, "eff": 0}

@onready var root: Control = $Root
var watts_label: Label
var wps_label: Label
var rep_label: Label
var phase_label: Label
var _fixed_box: VBoxContainer
var _temp_box: VBoxContainer
var _fixed_items: Dictionary = {}
var piece_row_labels: Dictionary = {}
var hint_label: Label
var tutorial_hint_label: Label
var save_indicator: Label
var pause_overlay: Label
var _paused: bool = false
var prompt_label: Label
var crosshair: ColorRect
var joy_bg: Control
var joy_knob: Control
var sprint_hint: Label
var loading_screen: Control

var sheet_upgrades: Control
var sheet_editor: Control
var sheet_projects: Control
var sheet_tools: Control
var _tools_station: String = ""
var sheet_aparato: Control
var _aparato_id: String = ""
var sheet_menu: Control
var _reset_armed: bool = false
var _reset_btn: Button
var _ach_labels: Dictionary = {}
var _ach_desc: Dictionary = {}
var _part_vals: Array[Label] = []
var overlay_bg: ColorRect
var piece_grid_box: HBoxContainer
var upgrade_list_box: VBoxContainer

var vol_slider: HSlider
var thick_slider: HSlider
var vol_val_label: Label
var thick_val_label: Label
var box_type_chips: HBoxContainer
var material_chips: HBoxContainer
var driver_size_chips: HBoxContainer
var driver_count_label: Label
var driver_cap_label: Label
var stat_bars: Dictionary = {}
var stat_labels: Dictionary = {}
var req_box: GridContainer
var _pending_autosize: bool = false
## Mediciones de alto en curso: solo la última manda.
var _autosize_run: int = 0
var _menu_body: VBoxContainer
var build_btn: Button
var _margin_hint_label: Label
var build_cost_label: Label



func fmt(n: float) -> String:
	if n < 1000.0:
		return str(floor(n * 10.0) / 10.0)
	var units := ["K", "M", "B", "T", "Qa", "Qi"]
	var u := -1
	var v := n
	while v >= 1000.0 and u < units.size() - 1:
		v /= 1000.0
		u += 1
	return "%.2f%s" % [v, units[u]]


func _ready() -> void:
	root.theme = UITheme.build()
	_build_hud()
	_build_save_indicator()
	_build_pause_overlay()
	_build_hint_and_look_layer()
	_build_joystick()
	_build_loading_screen()
	_build_sheet_upgrades()
	_build_sheet_editor()
	_build_sheet_projects()
	_build_sheet_tools()
	_build_sheet_aparato()
	_build_sheet_menu()

	GameState.state_changed.connect(_render_hud)
	GameState.offline_progress.connect(_on_offline_progress)
	GameState.job_finished.connect(func(_station, job):
		if String(job.get("kind", "")) in ["measure", "series"] and sheet_editor.visible:
			_render_models_list()
	)
	InputState.joystick_changed.connect(_on_joystick_changed)
	InputState.sprint_toggled.connect(_on_sprint_toggled)

	_render_hud()
	_update_slider_labels()
	_render_driver_size_chips()
	_clamp_driver_count()
	_recompute_stats()
	_apply_ui_scale()
	get_viewport().size_changed.connect(_apply_ui_scale)
	_start_game_loop_timers()


## Zoom uniforme de toda la interfaz (accesibilidad): se aplica sobre el
## Control raíz, con el centro de la pantalla como pivote para que no se
## desplace hacia una esquina al escalar.
func _apply_ui_scale() -> void:
	var s: float = clampf(float(GameState.settings.get("uiScale", 1.0)), 0.8, 1.0)
	root.pivot_offset = root.size / 2.0
	root.scale = Vector2.ONE * s


## Arranca los relojes del bucle de juego (tick pasivo, autoguardado, avisos
## iniciales). Se llama una sola vez desde _ready(): estaba dentro de
## _apply_ui_scale(), que se repite en cada redimensionado de ventana y cada
## cambio del slider de escala de interfaz — cada llamada creaba otra tanda
## de temporizadores que no se paraban nunca, así que redimensionar la
## ventana o arrastrar ese slider duplicaba para siempre el tick pasivo y el
## autoguardado, cada vez más rápido.
func _start_game_loop_timers() -> void:
	var t := Timer.new()
	t.wait_time = 0.1
	t.autostart = true
	add_child(t)
	t.timeout.connect(func():
		if not _paused:
			GameState.tick_passive(0.1)
		_render_hud()
		if sheet_upgrades.visible:
			_render_pieces()
	)

	var save_t := Timer.new()
	save_t.wait_time = 5.0
	save_t.autostart = true
	add_child(save_t)
	save_t.timeout.connect(func():
		GameState.save_game()
		_flash_save_indicator()
	)

	get_tree().create_timer(5.0).timeout.connect(func(): hint_label.visible = false)
	get_tree().create_timer(7.0).timeout.connect(func():
		if not InputState.sprinting:
			sprint_hint.modulate.a = 0.0
	)

	call_deferred("_hide_loading")


func _hide_loading() -> void:
	await get_tree().create_timer(0.3).timeout
	loading_screen.visible = false


func _input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed:
		if event.keycode == KEY_TAB:
			GameState.guide_advance(2)
			open_sheet("menu")
			get_tree().root.set_input_as_handled()
		elif event.keycode == KEY_P:
			_toggle_pause()
			get_tree().root.set_input_as_handled()


## Pausa de verdad (PENDIENTE.md A.3): antes, abrir el menú no detenía nada.
## La decisión es que las hojas sigan en vivo (es un tycoon: mirar las
## mejoras no debería parar la producción) y que la pausa sea un gesto
## aparte y explícito, con su propio aviso en pantalla.
func _toggle_pause() -> void:
	_paused = not _paused
	if pause_overlay:
		pause_overlay.visible = _paused
	if _paused:
		toast("⏸ Pausado")
	else:
		toast("▶ Reanudado")


func _build_pause_overlay() -> void:
	pause_overlay = Label.new()
	pause_overlay.text = "⏸ PAUSADO\nel taller no avanza — pulsa P para reanudar"
	pause_overlay.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_overlay.add_theme_font_size_override("font_size", FS_BODY)
	pause_overlay.add_theme_stylebox_override("normal", UITheme.plate())
	pause_overlay.set_anchors_preset(Control.PRESET_CENTER)
	pause_overlay.visible = false
	root.add_child(pause_overlay)


## ---------------- HUD ----------------

## Indicador discreto de autoguardado (PENDIENTE.md A.5: hoy se guarda cada
## 5s en silencio). No usa toast() porque saldría cada 5s y llenaría la cola;
## es una sola etiqueta en la esquina que aparece y se apaga sola.
func _build_save_indicator() -> void:
	save_indicator = Label.new()
	save_indicator.text = "✓ Guardado"
	save_indicator.add_theme_color_override("font_color", GOOD)
	save_indicator.add_theme_font_size_override("font_size", FS_SMALL)
	save_indicator.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	save_indicator.position = Vector2(-90, -24)
	save_indicator.modulate.a = 0.0
	root.add_child(save_indicator)


func _flash_save_indicator() -> void:
	if save_indicator == null:
		return
	save_indicator.modulate.a = 1.0
	var tw := create_tween()
	tw.tween_interval(1.0)
	tw.tween_property(save_indicator, "modulate:a", 0.0, 0.6)


func _juice(ctrl: Control) -> void:
	if ctrl == null:
		return
	ctrl.pivot_offset = ctrl.size / 2.0
	ctrl.scale = Vector2.ONE
	var orig_modulate: Color = ctrl.modulate
	var tw := create_tween()
	tw.tween_property(ctrl, "scale", Vector2(1.3, 1.3), 0.08)
	tw.tween_property(ctrl, "scale", Vector2.ONE, 0.22)
	var tw2 := create_tween()
	ctrl.modulate = Color(1.4, 1.4, 0.8)
	tw2.tween_property(ctrl, "modulate", orig_modulate, 0.3)


func _build_hud() -> void:
	var hud := VBoxContainer.new()
	hud.set_anchors_preset(Control.PRESET_TOP_LEFT)
	hud.add_theme_constant_override("separation", 2)
	root.add_child(hud)
	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_top", 28)
	hud.add_child(margin)
	var stack := VBoxContainer.new()
	stack.add_theme_constant_override("separation", GAP_SM)
	margin.add_child(stack)

	# cartera fija: W y reputación siempre en el mismo sitio
	var wallet := PanelContainer.new()
	wallet.add_theme_stylebox_override("panel", UITheme.plate())
	stack.add_child(wallet)
	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", GAP_MD)
	wallet.add_child(row1)

	# estado de la partida: producción, fase y piezas
	var plate := PanelContainer.new()
	plate.add_theme_stylebox_override("panel", UITheme.plate())
	stack.add_child(plate)
	var col := VBoxContainer.new()
	plate.add_child(col)
	watts_label = Label.new()
	watts_label.theme_type_variation = UITheme.DISPLAY_VARIATION
	watts_label.add_theme_font_size_override("font_size", FS_DISPLAY)
	watts_label.add_theme_color_override("font_color", ACCENT)
	var bolt_icon := TextureRect.new()
	bolt_icon.texture = Icons.get_tex("bolt", self)
	# el rayo va contra la cifra grande (FS_DISPLAY), así que necesita más
	# cuerpo que el resto de iconos para no quedar de adorno
	bolt_icon.custom_minimum_size = Vector2(28, 28)
	bolt_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	bolt_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bolt_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row1.add_child(bolt_icon)
	row1.add_child(watts_label)
	rep_label = Label.new()
	rep_label.add_theme_color_override("font_color", ACCENT2)
	var rep_icon := TextureRect.new()
	rep_icon.texture = Icons.get_tex("rep", self)
	rep_icon.custom_minimum_size = Vector2(22, 22)
	rep_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	rep_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rep_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	row1.add_child(_vrule())
	row1.add_child(rep_icon)
	row1.add_child(rep_label)
	row1.add_child(_vrule())
	var menu_btn := Button.new()
	menu_btn.text = "Menú"
	menu_btn.add_theme_font_override("font", load(UITheme.FONT_DISPLAY_PATH))
	menu_btn.add_theme_font_size_override("font_size", FS_ITEM)
	menu_btn.custom_minimum_size = Vector2(76, 30)
	menu_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
	menu_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu_btn.pressed.connect(func(): open_sheet("menu"))
	row1.add_child(menu_btn)

	wps_label = Label.new()
	wps_label.add_theme_color_override("font_color", MUTED)
	wps_label.add_theme_font_size_override("font_size", FS_BODY)
	col.add_child(wps_label)

	phase_label = Label.new()
	phase_label.add_theme_color_override("font_color", MUTED)
	phase_label.add_theme_font_size_override("font_size", FS_SMALL)
	col.add_child(phase_label)


	col.add_child(_rule())
	var piece_row := HBoxContainer.new()
	piece_row.add_theme_constant_override("separation", 12)
	col.add_child(piece_row)
	for entry in [["imanes", "magnet"], ["conos", "cone"], ["bobinas", "coil"], ["paneles", "panel"]]:
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 4)
		var ic := TextureRect.new()
		ic.texture = Icons.get_tex(entry[1], self)
		ic.custom_minimum_size = Vector2(18, 18)
		ic.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		hb.add_child(ic)
		var l := Label.new()
		l.add_theme_color_override("font_color", MUTED)
		l.add_theme_font_size_override("font_size", FS_SMALL)
		hb.add_child(l)
		piece_row.add_child(hb)
		piece_row_labels[entry[0]] = l

	_build_notify()


func _render_hud() -> void:
	watts_label.text = fmt(GameState.watts)
	wps_label.text = "+" + fmt(GameState.watts_per_sec) + "/s"
	rep_label.text = fmt(GameState.rep)
	phase_label.text = GameState.phase_name()
	_render_tutorial_hint()
	_render_jobs()
	set_fixed("salvage", "" if GameState.salvage_waiting <= 0 or GameState.station_busy("desguace")
		else "Desguace · %d lote%s esperando" % [GameState.salvage_waiting,
			"" if GameState.salvage_waiting == 1 else "s"], false, ACCENT)
	for k in piece_row_labels:
		(piece_row_labels[k] as Label).text = str(int(floor(GameState.pieces[k])))


## Un aviso fijo por puesto ocupado: qué hace y cuánto le queda. Al terminar
## el trabajo el aviso se va solo, porque set_fixed con texto vacío lo quita.
func _render_jobs() -> void:
	for st in GameState.STATIONS:
		var j: Dictionary = GameState.job_of(st)
		if j.is_empty():
			set_fixed("job_" + st, "")
			continue
		var kind: String = String(j.get("kind", ""))
		var what: String = JOB_NAMES.get(kind, kind)
		set_fixed("job_" + st, "%s · %s · %s" % [
			STATION_NAMES.get(st, st), what, _fmt_secs(GameState.job_left(st))], false, ACCENT2)


## Segundos en m:ss; por debajo de un minuto, solo segundos.
func _fmt_secs(secs: float) -> String:
	var t := int(ceil(maxf(secs, 0.0)))
	if t < 60:
		return "%d s" % t
	return "%d:%02d" % [t / 60, t % 60]


func _render_tutorial_hint() -> void:
	var hint := GameState.guide_text()
	tutorial_hint_label.visible = not hint.is_empty()
	if hint.is_empty():
		return
	tutorial_hint_label.text = hint


func _on_offline_progress(seconds: float) -> void:
	toast("Mientras no estabas: producción acumulada (%d min)" % int(round(seconds / 60.0)), false, 6.0)


## ---------------- hint / crosshair / prompt ----------------

func _build_hint_and_look_layer() -> void:
	hint_label = Label.new()
	hint_label.text = "Joystick para andar · desliza a la derecha para mirar · toca la dinamo para generar W, la estantería para mejoras y la mesa de diseño para fabricar altavoces"
	hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint_label.add_theme_font_size_override("font_size", FS_LABEL)
	hint_label.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint_label.position.y = -70
	hint_label.custom_minimum_size = Vector2(get_viewport().size.x, 0)
	hint_label.add_theme_stylebox_override("normal", UITheme.plate())
	root.add_child(hint_label)

	tutorial_hint_label = Label.new()
	tutorial_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	tutorial_hint_label.add_theme_font_size_override("font_size", FS_BODY)
	tutorial_hint_label.add_theme_color_override("font_color", Color.YELLOW)
	tutorial_hint_label.set_anchors_preset(Control.PRESET_TOP_WIDE)
	tutorial_hint_label.position.y = 20
	tutorial_hint_label.custom_minimum_size = Vector2(get_viewport().size.x, 0)
	tutorial_hint_label.add_theme_stylebox_override("normal", UITheme.plate())
	tutorial_hint_label.visible = false
	tutorial_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(tutorial_hint_label)

	crosshair = ColorRect.new()
	crosshair.color = Color(1, 1, 1, 0.55)
	crosshair.size = Vector2(6, 6)
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	crosshair.position = -crosshair.size / 2.0
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(crosshair)

	prompt_label = Label.new()
	prompt_label.add_theme_font_size_override("font_size", FS_BODY)
	prompt_label.add_theme_color_override("font_color", Color.WHITE)
	prompt_label.add_theme_stylebox_override("normal", UITheme.plate())
	prompt_label.set_anchors_preset(Control.PRESET_CENTER)
	prompt_label.position.y = 24
	prompt_label.visible = false
	prompt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(prompt_label)

	sprint_hint = Label.new()
	sprint_hint.text = "doble toque en el joystick: correr"
	sprint_hint.add_theme_font_size_override("font_size", FS_CAPTION)
	sprint_hint.add_theme_color_override("font_color", TEXT_HINT)
	sprint_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	sprint_hint.position = Vector2(22, -170)
	sprint_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(sprint_hint)

	var debug_hint := Label.new()
	debug_hint.text = "F3: cajas de colisión (debug)"
	debug_hint.add_theme_font_size_override("font_size", FS_CAPTION)
	debug_hint.add_theme_color_override("font_color", TEXT_HINT)
	debug_hint.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	debug_hint.position = Vector2(12, -30)
	debug_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(debug_hint)

	var look_hint := Label.new()
	look_hint.text = "deslizar aquí\npara mirar"
	look_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	look_hint.add_theme_font_size_override("font_size", FS_CAPTION)
	look_hint.add_theme_color_override("font_color", TEXT_HINT)
	look_hint.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	look_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# se separa del borde su propio ancho: con una x fija el texto se salía
	# de la pantalla en cuanto crecía la fuente
	look_hint.position = Vector2(-look_hint.get_combined_minimum_size().x - 16, -120)
	look_hint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(look_hint)


func show_look_prompt(label: String) -> void:
	prompt_label.text = label
	prompt_label.visible = true
	crosshair.color = ACCENT


func hide_look_prompt() -> void:
	prompt_label.visible = false
	crosshair.color = Color(1, 1, 1, 0.55)


func hide_walk_hint() -> void:
	hint_label.visible = false


## ---------------- joystick visual ----------------

func _build_joystick() -> void:
	joy_bg = Control.new()
	joy_bg.size = Vector2(116, 116)
	joy_bg.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	joy_bg.position = Vector2(22, -142)
	joy_bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(joy_bg)
	var bg_circle := ColorRect.new()
	bg_circle.color = Color(1, 1, 1, 0.14)
	bg_circle.size = joy_bg.size
	bg_circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_bg.add_child(bg_circle)
	joy_knob = Control.new()
	joy_knob.size = Vector2(52, 52)
	joy_knob.position = joy_bg.size / 2.0 - joy_knob.size / 2.0
	joy_knob.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_bg.add_child(joy_knob)
	var knob_circle := ColorRect.new()
	knob_circle.color = Color(1.0, 0.69, 0.13, 0.85)
	knob_circle.size = joy_knob.size
	knob_circle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	joy_knob.add_child(knob_circle)


func _on_joystick_changed(vec: Vector2) -> void:
	joy_knob.position = joy_bg.size / 2.0 - joy_knob.size / 2.0 + vec


func _on_sprint_toggled(sprinting: bool) -> void:
	sprint_hint.modulate.a = 1.0 if sprinting else 0.55


## ---------------- toast ----------------

## Columna de notificaciones (arriba a la derecha): arriba las fijas, que
## quedan hasta que cambian; debajo las temporales, que se desvanecen.
func _build_notify() -> void:
	var box := VBoxContainer.new()
	box.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	box.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	box.offset_right = -14
	box.offset_top = 28
	box.add_theme_constant_override("separation", GAP_SM)
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	_fixed_box = VBoxContainer.new()
	_fixed_box.add_theme_constant_override("separation", GAP_SM)
	_fixed_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_fixed_box)
	_temp_box = VBoxContainer.new()
	_temp_box.add_theme_constant_override("separation", GAP_SM)
	_temp_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	box.add_child(_temp_box)


func _make_notice(color: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_size_override("font_size", FS_LABEL)
	l.add_theme_color_override("font_color", color)
	l.add_theme_stylebox_override("normal", UITheme.plate())
	l.custom_minimum_size = Vector2(NOTICE_W, 0)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


## Notificación fija: se muestra con la clave dada hasta que se llame con texto vacío.
func set_fixed(key: String, text: String, bad: bool = false, color: Color = TEXT) -> void:
	if _fixed_box == null:
		return
	if text == "":
		if _fixed_items.has(key):
			(_fixed_items[key] as Label).queue_free()
			_fixed_items.erase(key)
		return
	var l: Label = _fixed_items.get(key)
	if l == null:
		l = _make_notice(color)
		_fixed_box.add_child(l)
		_fixed_items[key] = l
	l.text = text
	l.add_theme_color_override("font_color", BAD if bad else color)


## Notificación temporal: se desvanece sola; como mucho 4 a la vez.
func toast(msg: String, bad: bool = false, secs: float = 2.2) -> void:
	if _temp_box == null:
		return
	var l := _make_notice(BAD if bad else GOOD)
	l.text = msg
	_temp_box.add_child(l)
	if _temp_box.get_child_count() > 4:
		_temp_box.get_child(0).queue_free()
	var tw := create_tween()
	tw.tween_interval(secs)
	tw.tween_property(l, "modulate:a", 0.0, 0.4)
	tw.tween_callback(l.queue_free)


## ---------------- loading ----------------

func _build_loading_screen() -> void:
	loading_screen = ColorRect.new()
	loading_screen.color = Color8(0x0b, 0x0c, 0x10)
	loading_screen.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.add_child(loading_screen)
	var label := Label.new()
	label.text = "Montando el taller…"
	label.add_theme_color_override("font_color", MUTED)
	label.set_anchors_preset(Control.PRESET_CENTER)
	loading_screen.add_child(label)


## ---------------- sheets: comunes ----------------

func _build_overlay_once() -> void:
	if overlay_bg:
		return
	overlay_bg = ColorRect.new()
	overlay_bg.color = Color(0, 0, 0, 0.5)
	overlay_bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	overlay_bg.visible = false
	root.add_child(overlay_bg)
	overlay_bg.gui_input.connect(func(e):
		if (e is InputEventMouseButton and e.pressed) or (e is InputEventScreenTouch and e.pressed):
			close_sheets()
	)


## Hoja de altura fija: cabecera arriba, páginas en horizontal y barra de
## navegación abajo. Nada se desplaza en vertical; el contenido se reparte
## en páginas (ver _add_page) y se cambia de página con ‹ › o arrastrando.
func _sheet_panel(title: String, max_h: float = SHEET_MAX_H) -> Panel:
	_build_overlay_once()
	var panel := Panel.new()
	panel.set_anchors_preset(Control.PRESET_CENTER)
	panel.visible = false
	panel.set_meta("max_h", max_h)
	root.add_child(panel)
	_fit_sheet(panel)
	get_viewport().size_changed.connect(func(): _fit_sheet(panel))

	var frame := VBoxContainer.new()
	frame.set_anchors_preset(Control.PRESET_FULL_RECT)
	frame.offset_left = UITheme.SHEET_PAD_X
	frame.offset_right = -UITheme.SHEET_PAD_X
	frame.offset_top = UITheme.SHEET_PAD_Y
	frame.offset_bottom = -UITheme.SHEET_PAD_Y
	frame.add_theme_constant_override("separation", GAP_SM)
	panel.add_child(frame)

	var header := HBoxContainer.new()
	frame.add_child(header)
	# hueco izquierdo del ancho del botón de cerrar: así el título queda
	# centrado en la hoja y no desplazado por el botón
	var lspacer := Control.new()
	lspacer.custom_minimum_size = Vector2(CLOSE_BTN_W, 0)
	header.add_child(lspacer)
	var title_label := Label.new()
	title_label.text = title
	title_label.theme_type_variation = UITheme.DISPLAY_VARIATION
	title_label.add_theme_font_size_override("font_size", FS_TITLE)
	title_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(title_label)
	var close_btn := Button.new()
	close_btn.text = "×"
	close_btn.add_theme_font_size_override("font_size", FS_TITLE)
	close_btn.custom_minimum_size = Vector2(CLOSE_BTN_W, 32)
	close_btn.pressed.connect(close_sheets)
	header.add_child(close_btn)
	# la cabecera se separa del cuerpo con una línea, no con un hueco
	frame.add_child(_rule())

	var pager := ScrollContainer.new()
	pager.size_flags_vertical = Control.SIZE_EXPAND_FILL
	# SHOW_NEVER y no DISABLED: con DISABLED el contenedor impone la altura de
	# su contenido como mínimo y empuja la fila de flechas fuera de la pestaña
	pager.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	pager.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_NEVER
	# nada del contenido se dibuja fuera del área libre de la pestaña
	pager.clip_contents = true
	frame.add_child(pager)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 0)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pager.add_child(row)

	var nav := HBoxContainer.new()
	nav.alignment = BoxContainer.ALIGNMENT_CENTER
	nav.add_theme_constant_override("separation", GAP_MD)
	frame.add_child(nav)
	var prev_btn := Button.new()
	prev_btn.text = "‹"
	prev_btn.custom_minimum_size = Vector2(40, 32)
	prev_btn.focus_mode = Control.FOCUS_NONE
	nav.add_child(prev_btn)
	var page_label := Label.new()
	page_label.add_theme_color_override("font_color", MUTED)
	page_label.add_theme_font_size_override("font_size", FS_LABEL)
	nav.add_child(page_label)
	var next_btn := Button.new()
	next_btn.text = "›"
	next_btn.custom_minimum_size = Vector2(40, 32)
	next_btn.focus_mode = Control.FOCUS_NONE
	nav.add_child(next_btn)

	panel.set_meta("pager", pager)
	panel.set_meta("pages_row", row)
	panel.set_meta("pages", [])
	panel.set_meta("page_idx", 0)
	panel.set_meta("page_label", page_label)
	panel.set_meta("nav", nav)
	panel.set_meta("prev_btn", prev_btn)
	panel.set_meta("next_btn", next_btn)
	prev_btn.pressed.connect(func(): _go_page(panel, int(panel.get_meta("page_idx")) - 1))
	next_btn.pressed.connect(func(): _go_page(panel, int(panel.get_meta("page_idx")) + 1))
	pager.resized.connect(func():
		for pg in panel.get_meta("pages"):
			(pg as Control).custom_minimum_size.x = pager.size.x
		# tras medir, la página en curso vuelve a su sitio exacto
		_snap_page(panel))

	var first := _add_page(panel)
	panel.set_meta("content", first)
	return panel


## Pestaña centrada de tamaño fijo: ancho y alto máximos de la hoja, sin
## llenar la pantalla. Se recalcula si cambia el tamaño de la ventana.
## Rejilla de los formularios: etiqueta y valor con ancho fijo, para que las
## filas de una misma hoja queden alineadas en columna.
## Páginas fijas del editor (diseño y pedido); las siguientes son de modelos.
const EDITOR_PAGES_FIXED := 2
## Modelos por página: los que caben en el alto libre de la pestaña.
const MODELS_PER_PAGE := 10
## Mejoras: en la primera página comparten sitio con las piezas, así que
## caben menos que en las siguientes.
const UPGRADES_FIRST_PAGE := 4
const UPGRADES_PER_PAGE := 4

## Ancho de las notificaciones: holgado para que un aviso normal no se parta.
const NOTICE_W := 300
## Ancho del botón de cerrar, también del hueco que lo equilibra a la izquierda.
const CLOSE_BTN_W := 40
## Alto de una tecla dibujada; una de una letra es además así de ancha.
const KEYCAP_H := 30
## Nombres de puesto y de trabajo para los avisos del HUD.
const STATION_NAMES := {"mesa": "Mesa", "desguace": "Desguace", "proyectos": "Proyectos", "linea": "Línea", "escucha": "Escucha"}
const JOB_NAMES := {"dismantle": "Desmontando", "salvage": "Desguazando", "project": "Proyecto", "series": "Serie", "measure": "Midiendo"}
## Letra serigrafiada de la tecla: por debajo de la escala de texto, que es
## para leer, no para etiquetar una tecla.
const KEYCAP_FS := 13

const SHEET_MAX_W := 760.0
const SHEET_MAX_H := 480.0


func _fit_sheet(panel: Control) -> void:
	var vp := get_viewport().get_visible_rect().size
	var w := minf(SHEET_MAX_W, vp.x - 40.0)
	var h := minf(float(panel.get_meta("max_h", SHEET_MAX_H)), vp.y - 160.0)
	panel.offset_left = -w / 2.0
	panel.offset_right = w / 2.0
	panel.offset_top = -h / 2.0
	panel.offset_bottom = h / 2.0


## Añade una página al final de la hoja y devuelve su VBox de contenido.
func _add_page(panel: Control) -> VBoxContainer:
	var pager: ScrollContainer = panel.get_meta("pager")
	var pg := VBoxContainer.new()
	pg.add_theme_constant_override("separation", GAP_SM)
	pg.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pg.custom_minimum_size.x = pager.size.x
	(panel.get_meta("pages_row") as HBoxContainer).add_child(pg)
	(panel.get_meta("pages") as Array).append(pg)
	_update_page_label(panel)
	return pg


func _go_page(panel: Control, idx: int) -> void:
	var pages: Array = panel.get_meta("pages")
	idx = clampi(idx, 0, pages.size() - 1)
	panel.set_meta("page_idx", idx)
	var pager: ScrollContainer = panel.get_meta("pager")
	# una transición cancela la anterior: dos a la vez dejaban el carrusel
	# en una página y el contador en otra
	var old = panel.get_meta("page_tween") if panel.has_meta("page_tween") else null
	if old != null and (old as Tween).is_valid():
		(old as Tween).kill()
	if pager.size.x <= 0.0:
		# aún sin medir (la hoja acaba de abrirse): salta sin animar en
		# cuanto el contenedor tenga tamaño
		_snap_page(panel)
	else:
		var tw := create_tween()
		tw.tween_property(pager, "scroll_horizontal", int(idx * pager.size.x), 0.18)
		panel.set_meta("page_tween", tw)
	_update_page_label(panel)


## Coloca el carrusel en la página actual una vez el contenedor tiene su
## tamaño final: fijarlo antes lo recorta al ancho aún sin crecer.
## Da a la hoja el alto justo de su página más alta, más la cabecera, las
## flechas y los huecos. Así la fila de flechas nunca queda fuera y no sobra
## aire aunque el contenido cambie (p. ej. al crecer la lista de modelos).
func _autosize_sheet(panel: Control) -> void:
	# si entra otra medición después, esta se abandona: dos a la vez dejaban
	# la hoja con el alto de la pestaña anterior
	_autosize_run += 1
	var run := _autosize_run
	var pager: ScrollContainer = panel.get_meta("pager")
	# dos pasadas: la primera da el alto, y al cambiarlo cambian los anchos y
	# con ellos las líneas de los textos, así que la segunda lo afina
	for _pass in 2:
		await get_tree().process_frame
		if run != _autosize_run or not is_instance_valid(pager) or pager.size.y <= 0.0:
			return
		if panel == sheet_menu and _menu_body != null:
			# la hoja se ciñe a la pestaña visible: reservar el alto de la
			# más alta dejaba aire debajo de las otras dos
			_menu_body.custom_minimum_size.y = 0
		await get_tree().process_frame
		if run != _autosize_run:
			return
		var tallest := 0.0
		for pg in (panel.get_meta("pages") as Array):
			tallest = maxf(tallest, (pg as Control).get_combined_minimum_size().y)
		# todo lo que la hoja gasta fuera del carrusel, sea cual sea su alto
		var chrome: float = panel.size.y - pager.size.y
		panel.set_meta("max_h", ceilf(tallest + chrome))
		_fit_sheet(panel)
	_snap_page(panel)


func _snap_page(panel: Control) -> void:
	var pager: ScrollContainer = panel.get_meta("pager")
	await get_tree().process_frame
	await get_tree().process_frame
	if is_instance_valid(pager):
		pager.scroll_horizontal = int(int(panel.get_meta("page_idx", 0)) * pager.size.x)


func _update_page_label(panel: Control) -> void:
	var pages: Array = panel.get_meta("pages")
	var lbl: Label = panel.get_meta("page_label")
	var idx := int(panel.get_meta("page_idx"))
	lbl.text = "%d / %d" % [idx + 1, pages.size()]
	(panel.get_meta("nav") as Control).visible = pages.size() > 1
	# en los extremos la flecha no lleva a ninguna parte: se apaga
	(panel.get_meta("prev_btn") as Button).disabled = idx <= 0
	(panel.get_meta("next_btn") as Button).disabled = idx >= pages.size() - 1


func open_sheet(name: String, param: String = "") -> void:
	close_sheets()
	overlay_bg.visible = true
	_pending_autosize = true
	if name == "upgrades":
		sheet_upgrades.visible = true
		_render_pieces()
		_render_upgrades()
	elif name == "editor":
		sheet_editor.visible = true
		_render_driver_size_chips()
		_recompute_stats()
		_render_models_list()
		_go_page(sheet_editor, EDITOR_PAGES_FIXED if param == "models" else 0)
	elif name == "proyectos":
		sheet_projects.visible = true
		_render_projects_sheet()
	elif name == "tools":
		sheet_tools.visible = true
		_tools_station = param
		_render_tools_sheet()
	elif name == "aparato":
		sheet_aparato.visible = true
		_aparato_id = param
		_render_aparato_sheet()
	elif name == "menu":
		sheet_menu.visible = true
		_reset_armed = false
		_reset_btn.text = "Reiniciar partida"
		_show_menu_tab(0)
		_refresh_achievements()
	if _pending_autosize:
		_pending_autosize = false
		var open_panel: Control = _visible_sheet()
		if open_panel != null:
			_autosize_sheet(open_panel)


func _visible_sheet() -> Control:
	for p in [sheet_upgrades, sheet_editor, sheet_projects, sheet_tools, sheet_aparato, sheet_menu]:
		if p != null and p.visible:
			return p
	return null


func close_sheets() -> void:
	sheet_upgrades.visible = false
	sheet_editor.visible = false
	sheet_projects.visible = false
	sheet_tools.visible = false
	sheet_aparato.visible = false
	sheet_menu.visible = false
	if overlay_bg:
		overlay_bg.visible = false


func any_sheet_open() -> bool:
	return sheet_upgrades.visible or sheet_editor.visible or sheet_projects.visible \
		or sheet_tools.visible or sheet_aparato.visible or sheet_menu.visible


## ---------------- sheet: menú (ajustes, logros, reinicio) ----------------

var _menu_tab_btns: Array[Button] = []
var _menu_pages: Array[Control] = []


func _build_sheet_projects() -> void:
	sheet_projects = _sheet_panel("Banco de proyectos", 300.0)
	var vb: VBoxContainer = sheet_projects.get_meta("content")

	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", GAP_SM)
	vb.add_child(box)

	for kind in GameState.PIECE_ORDER:
		var btn := Button.new()
		btn.text = "Mejorar: %s · %s W" % [GameState.PIECE_TYPES[kind]["name"], int(GameState.PIECE_PROJECTS[kind]["cost"])]
		btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.pressed.connect(func():
			if GameState.start_project(kind):
				toast("Mejorando: " + GameState.PIECE_TYPES[kind]["name"])
				close_sheets()
			else:
				toast("No hay suficientes W", true)
		)
		_style_chip(btn)
		box.add_child(btn)


func _render_projects_sheet() -> void:
	pass


## ---------------- sheet: herramientas (equipar / desequipar) ----------------

func _build_sheet_tools() -> void:
	sheet_tools = _sheet_panel("Herramientas", 300.0)
	var vb: VBoxContainer = sheet_tools.get_meta("content")
	var box := VBoxContainer.new()
	box.name = "tools_box"
	box.add_theme_constant_override("separation", GAP_SM)
	vb.add_child(box)


func _render_tools_sheet() -> void:
	var vb: VBoxContainer = sheet_tools.get_meta("content")
	var box: VBoxContainer = vb.get_node("tools_box")
	for c in box.get_children():
		c.queue_free()

	var station := _tools_station
	var equipped: Array = GameState.tools_at(station)
	var max_slots: int = 1 + GameState.station_level(station)

	var header := Label.new()
	header.text = "%s · nivel %d · ranuras: %d/%d" % [STATION_NAMES.get(station, station), GameState.station_level(station) + 1, equipped.size(), max_slots]
	header.add_theme_color_override("font_color", MUTED)
	header.add_theme_font_size_override("font_size", FS_LABEL)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(header)

	var level_cost := GameState.station_level_cost(station)
	if level_cost >= 0:
		var level_btn := Button.new()
		level_btn.text = "Subir de nivel (%s W · +1 ranura)" % fmt(float(level_cost))
		level_btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		level_btn.disabled = GameState.watts < float(level_cost)
		level_btn.pressed.connect(func():
			if GameState.level_up_station(station):
				_juice(watts_label)
				toast("Nivel subido: " + STATION_NAMES.get(station, station))
			else:
				toast("No llega: faltan %s W" % fmt(float(level_cost) - GameState.watts), true)
			_render_tools_sheet()
		)
		_style_chip(level_btn)
		box.add_child(level_btn)

	for tool_id in GameState.TOOLS:
		var def: Dictionary = GameState.TOOLS[tool_id]
		if String(def["station"]) != station:
			continue
		var is_on: bool = equipped.has(tool_id)
		var is_bought: bool = GameState.tools_bought.get(tool_id, false)
		var cost: float = float(def.get("cost", 0.0))
		var btn := Button.new()
		var label := String(def["name"])
		if not is_bought:
			label += " (%s W)" % fmt(cost)
		btn.text = ("✓ " if is_on else "") + label
		btn.alignment = HORIZONTAL_ALIGNMENT_CENTER
		btn.pressed.connect(func():
			if is_on:
				GameState.unequip_tool(station, tool_id)
				toast("Desequipada: " + String(def["name"]))
			else:
				if not is_bought and GameState.watts < cost:
					toast("No llega: faltan %s W" % fmt(cost - GameState.watts), true)
				elif equipped.size() >= max_slots:
					toast("No hay ranuras libres", true)
				elif GameState.equip_tool(station, tool_id):
					_juice(watts_label)
					toast(("Comprada y equipada: " if not is_bought else "Equipada: ") + String(def["name"]))
				else:
					toast("No se pudo equipar", true)
			_render_tools_sheet()
		)
		_style_chip(btn)
		box.add_child(btn)

		var desc := Label.new()
		desc.text = String(def.get("desc", ""))
		desc.add_theme_color_override("font_color", MUTED)
		desc.add_theme_font_size_override("font_size", FS_LABEL)
		desc.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(desc)


## ---------------- sheet: aparato hallado (reparar con piezas) ----------------

func _build_sheet_aparato() -> void:
	sheet_aparato = _sheet_panel("Aparato hallado", 320.0)
	var vb: VBoxContainer = sheet_aparato.get_meta("content")
	var box := VBoxContainer.new()
	box.name = "aparato_box"
	box.add_theme_constant_override("separation", GAP_SM)
	vb.add_child(box)


func _render_aparato_sheet() -> void:
	var vb: VBoxContainer = sheet_aparato.get_meta("content")
	var box: VBoxContainer = vb.get_node("aparato_box")
	for c in box.get_children():
		c.queue_free()

	var id := _aparato_id
	var def: Dictionary = GameState.appliance_def(id)
	if def.is_empty():
		return
	var rarity: Dictionary = GameState.rarity_def(String(def["rarity"]))
	var piece_names := {"conos": "Conos", "imanes": "Imanes", "bobinas": "Bobinas", "paneles": "Paneles"}

	var header := Label.new()
	header.text = "%s · %s" % [String(def["name"]), String(rarity["name"])]
	header.add_theme_color_override("font_color", rarity["color"])
	header.add_theme_font_size_override("font_size", FS_LABEL)
	header.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	box.add_child(header)

	if bool(GameState.appliance_repaired.get(id, false)):
		var done := Label.new()
		done.text = "✓ Reparado"
		done.add_theme_color_override("font_color", GOOD)
		done.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		box.add_child(done)
		return

	var slots: Dictionary = GameState.appliance_slots(id)
	var filled: Dictionary = GameState.appliance_filled(id)
	for piece_kind in slots:
		var need := int(slots[piece_kind])
		var have := int(filled.get(piece_kind, 0))
		var row := HBoxContainer.new()
		row.alignment = BoxContainer.ALIGNMENT_CENTER
		row.add_theme_constant_override("separation", GAP_SM)
		box.add_child(row)

		var lbl := Label.new()
		lbl.text = "%s %d/%d" % [piece_names.get(piece_kind, piece_kind), have, need]
		lbl.add_theme_color_override("font_color", GOOD if have >= need else TEXT)
		row.add_child(lbl)

		if have < need:
			var btn := Button.new()
			var stock := int(GameState.pieces.get(piece_kind, 0.0))
			btn.text = "Meter 1 (tienes %d)" % stock
			btn.disabled = stock <= 0
			btn.pressed.connect(func():
				if GameState.fill_appliance_slot(id, piece_kind):
					_render_aparato_sheet()
					if bool(GameState.appliance_repaired.get(id, false)):
						toast(String(def["name"]) + " reparado — gracias por la pieza")
				else:
					toast("No tienes esa pieza", true)
			)
			_style_chip(btn)
			row.add_child(btn)


func _build_sheet_menu() -> void:
	sheet_menu = _sheet_panel("Menú", 275.0)
	var vb: VBoxContainer = sheet_menu.get_meta("content")

	# fila de pestañas: centradas bajo el título y con la misma letra que los
	# rótulos de sección, porque es lo que son; la activa lleva fondo gris
	# claro (UITheme.tab_style)
	var tabs := HBoxContainer.new()
	tabs.alignment = BoxContainer.ALIGNMENT_CENTER
	tabs.add_theme_constant_override("separation", GAP_MD)
	vb.add_child(tabs)
	var names := ["Ajustes", "Logros", "Partida"]
	for i in names.size():
		var b := Button.new()
		b.text = names[i].to_upper()
		b.flat = true
		b.add_theme_font_override("font", load(UITheme.FONT_DISPLAY_PATH))
		b.add_theme_font_size_override("font_size", FS_SUBTITLE)
		b.pressed.connect(func(): _show_menu_tab(i))
		tabs.add_child(b)
		_menu_tab_btns.append(b)
	vb.add_child(_rule())

	# páginas: una visible a la vez, dentro de un cuerpo cuyo alto es el de la
	# pestaña más alta, para que la hoja no cambie de tamaño al cambiar de una
	# a otra ni recorte a las demás
	_menu_body = VBoxContainer.new()
	_menu_body.add_theme_constant_override("separation", 0)
	vb.add_child(_menu_body)

	var ajustes := VBoxContainer.new()
	ajustes.add_theme_constant_override("separation", GAP_SM)
	_menu_body.add_child(ajustes)
	_menu_pages.append(ajustes)
	# el bloque de deslizadores también lleva rótulo, como Controles: si no,
	# la pestaña abría con dos filas sueltas bajo las pestañas
	_add_section(ajustes, "Sensibilidad y sonido")
	var form := _form_grid(ajustes)
	_add_slider_row(form, "Sensibilidad de mirada", 0.4, 2.0, 0.05, GameState.settings["sens"], "sens")
	_add_slider_row(form, "Volumen de efectos", 0.0, 1.0, 0.05, GameState.settings["volume"], "volume")
	_add_slider_row(form, "Volumen de música", 0.0, 1.0, 0.05, GameState.settings["music"], "music")
	_add_slider_row(form, "Campo de visión", 60.0, 100.0, 1.0, GameState.settings["fov"], "fov")
	# solo encoger: agrandar desde el centro saca del encuadre los paneles
	# pegados a una esquina (anclados con margen fijo, no por porcentaje)
	_add_slider_row(form, "Tamaño de interfaz", 0.8, 1.0, 0.05, GameState.settings["uiScale"], "uiScale")

	var invert_row := HBoxContainer.new()
	invert_row.add_theme_constant_override("separation", GAP_SM)
	ajustes.add_child(invert_row)
	var invert_check := CheckButton.new()
	invert_check.button_pressed = bool(GameState.settings["invertY"])
	invert_check.pressed.connect(func():
		GameState.settings["invertY"] = invert_check.button_pressed
		GameState.save_settings()
	)
	invert_row.add_child(invert_check)
	var invert_lbl := Label.new()
	invert_lbl.text = "Invertir eje Y (mirar)"
	invert_row.add_child(invert_lbl)

	_add_section(ajustes, "Controles")
	# cuatro columnas: teclas y descripción, dos parejas por fila, para que
	# todas las teclas y todas las descripciones queden en vertical
	var keys := GridContainer.new()
	keys.columns = 4
	keys.add_theme_constant_override("h_separation", GAP_MD)
	keys.add_theme_constant_override("v_separation", GAP_SM)
	ajustes.add_child(keys)
	_add_key_row(keys, ["W", "A", "S", "D"], "Moverse")
	_add_key_row(keys, ["Mayús"], "Correr")
	_add_key_row(keys, ["Deslizar"], "Mirar alrededor")
	_add_key_row(keys, ["F3"], "Ver cajas de colisión")
	_add_key_row(keys, ["P"], "Pausar / reanudar")

	var logros := GridContainer.new()
	logros.columns = 2
	logros.add_theme_constant_override("h_separation", GAP_LG)
	logros.add_theme_constant_override("v_separation", GAP_MD)
	_menu_body.add_child(logros)
	_menu_pages.append(logros)
	for a in GameState.ACHIEVEMENTS_DEF:
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 0)
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		logros.add_child(cell)
		var t := Label.new()
		t.add_theme_font_size_override("font_size", FS_LABEL)
		cell.add_child(t)
		var d := Label.new()
		d.add_theme_font_size_override("font_size", FS_SMALL)
		d.add_theme_color_override("font_color", TEXT_HINT)
		d.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cell.add_child(d)
		_ach_labels[a["id"]] = t
		_ach_desc[a["id"]] = d

	var partida := VBoxContainer.new()
	partida.add_theme_constant_override("separation", GAP_SM)
	_menu_body.add_child(partida)
	_menu_pages.append(partida)
	var stats := GridContainer.new()
	# dos columnas: el nombre de la fase es largo y con cuatro se salía de la
	# hoja; aquí cabe entero y la rejilla sigue siendo densa
	stats.columns = 2
	stats.add_theme_constant_override("h_separation", GAP_SM)
	stats.add_theme_constant_override("v_separation", GAP_SM)
	partida.add_child(stats)
	for cap in ["Total ganado", "Fase", "Reformas", "Logros"]:
		var tile := PanelContainer.new()
		tile.add_theme_stylebox_override("panel", UITheme.plate())
		tile.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		stats.add_child(tile)
		var tv := VBoxContainer.new()
		tv.add_theme_constant_override("separation", 0)
		tile.add_child(tv)
		var v := Label.new()
		v.theme_type_variation = UITheme.DISPLAY_VARIATION
		v.add_theme_font_size_override("font_size", FS_VALUE)
		v.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		tv.add_child(v)
		var c := Label.new()
		c.text = cap
		c.add_theme_color_override("font_color", MUTED)
		c.add_theme_font_size_override("font_size", FS_SMALL)
		tv.add_child(c)
		_part_vals.append(v)
	var save_now_btn := Button.new()
	save_now_btn.text = "Guardar ahora"
	save_now_btn.pressed.connect(func():
		GameState.save_game()
		_flash_save_indicator()
		toast("Partida guardada")
	)
	partida.add_child(save_now_btn)

	partida.add_child(_rule())
	var warn := Label.new()
	warn.text = "Borra el progreso y vuelve al taller vacío."
	warn.add_theme_color_override("font_color", TEXT_HINT)
	warn.add_theme_font_size_override("font_size", FS_LABEL)
	partida.add_child(warn)
	_reset_btn = Button.new()
	_reset_btn.text = "Reiniciar partida"
	_reset_btn.pressed.connect(_on_reset_pressed)
	partida.add_child(_reset_btn)

	_show_menu_tab(0)


## Rejilla de formulario: etiqueta, control y valor. Las columnas se alinean
## solas con el texto más ancho, sin anchos fijos que se quedan cortos al
## cambiar el tamaño de letra.
func _form_grid(parent: Control) -> GridContainer:
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", GAP_MD)
	g.add_theme_constant_override("v_separation", GAP_SM)
	parent.add_child(g)
	return g


func _add_slider_row(grid: GridContainer, text: String, lo: float, hi: float, step: float, value: float, key: String) -> void:
	var lbl := Label.new()
	lbl.text = text
	grid.add_child(lbl)
	var sl := HSlider.new()
	sl.min_value = lo
	sl.max_value = hi
	sl.step = step
	sl.value = value
	sl.custom_minimum_size = Vector2(220, 0)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(sl)
	var val := Label.new()
	val.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	val.add_theme_color_override("font_color", TEXT_HINT)
	val.add_theme_font_size_override("font_size", FS_LABEL)
	val.text = _fmt_slider(key, value)
	grid.add_child(val)
	sl.value_changed.connect(func(v):
		GameState.settings[key] = v
		val.text = _fmt_slider(key, v)
		GameState.save_settings()
		if key == "uiScale":
			_apply_ui_scale()
		if key == "music":
			get_tree().call_group("sfx", "apply_music_volume"))


func _fmt_slider(key: String, v: float) -> String:
	if key == "sens":
		return "×%.2f" % v
	if key == "fov":
		return "%d°" % roundi(v)
	return "%d %%" % roundi(v * 100.0)


## Línea horizontal de 1 px: separa bloques sin gastar aire.
func _rule() -> ColorRect:
	var r := ColorRect.new()
	r.color = UITheme.RULE
	r.custom_minimum_size = Vector2(0, 1)
	r.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return r


## Línea vertical: separa los bloques de una fila (cartera del HUD).
func _vrule(h: float = 22.0) -> ColorRect:
	var r := ColorRect.new()
	r.color = UITheme.RULE
	r.custom_minimum_size = Vector2(1, h)
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	return r


## Subtítulo de sección: misma familia que el título de la hoja pero menor,
## para que se distinga del cuerpo sin competir con la cabecera.
func _section_title(text: String) -> Label:
	var l := Label.new()
	l.text = text.to_upper()
	l.theme_type_variation = UITheme.DISPLAY_VARIATION
	l.add_theme_color_override("font_color", TEXT_HINT)
	l.add_theme_font_size_override("font_size", FS_SUBTITLE)
	return l


func _add_key_row(grid: GridContainer, keys: Array, desc: String) -> void:
	var caps := HBoxContainer.new()
	caps.add_theme_constant_override("separation", GAP_SM)
	grid.add_child(caps)
	for k in keys:
		var pc := PanelContainer.new()
		pc.add_theme_stylebox_override("panel", UITheme.keybind_style())
		# una tecla de una letra es cuadrada, como en un teclado de verdad;
		# las de nombre largo crecen a lo ancho y conservan el alto
		pc.custom_minimum_size = Vector2(KEYCAP_H if str(k).length() <= 2 else 0, KEYCAP_H)
		pc.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		caps.add_child(pc)
		var face := VBoxContainer.new()
		face.add_theme_constant_override("separation", 0)
		pc.add_child(face)
		# luz en el filo de arriba: una línea de 1 px, no una franja; con
		# el canto oscuro de abajo da el relieve de un keycap
		var gloss := ColorRect.new()
		gloss.color = Color(1, 1, 1, 0.22)
		gloss.custom_minimum_size = Vector2(0, 1)
		face.add_child(gloss)
		var l := Label.new()
		l.text = k
		# la letra de una tecla es un rótulo serigrafiado, más pequeña que
		# el texto que la acompaña
		l.add_theme_font_size_override("font_size", KEYCAP_FS)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		face.add_child(l)
	var d := Label.new()
	d.text = desc
	d.add_theme_color_override("font_color", TEXT_HINT)
	d.add_theme_font_size_override("font_size", FS_LABEL)
	d.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(d)


func _refresh_partida() -> void:
	var done := 0
	for a in GameState.ACHIEVEMENTS_DEF:
		if GameState.achievements.get(a["id"], false):
			done += 1
	_part_vals[0].text = "%d W" % roundi(GameState.total_earned)
	_part_vals[1].text = GameState.phase_name()
	_part_vals[2].text = "%d/%d" % [GameState.reforms_done.size(), GameState.REFORMS_DEF.size()]
	_part_vals[3].text = "%d/%d" % [done, GameState.ACHIEVEMENTS_DEF.size()]


func _show_menu_tab(idx: int) -> void:
	for i in _menu_pages.size():
		_menu_pages[i].visible = i == idx
		var on := i == idx
		var btn := _menu_tab_btns[i]
		var sb := UITheme.tab_style(on)
		btn.add_theme_stylebox_override("normal", sb)
		btn.add_theme_stylebox_override("hover", sb)
		btn.add_theme_stylebox_override("pressed", sb)
		btn.add_theme_color_override("font_color", TEXT if on else TEXT_HINT)
	# cada pestaña tiene su alto: la hoja lo sigue en vez de reservar el mayor
	if sheet_menu != null and sheet_menu.visible:
		_autosize_sheet(sheet_menu)


func _refresh_achievements() -> void:
	for a in GameState.ACHIEVEMENTS_DEF:
		var t: Label = _ach_labels[a["id"]]
		var done: bool = GameState.achievements.get(a["id"], false)
		t.text = ("✔ " if done else "○ ") + a["name"]
		t.add_theme_color_override("font_color", GOOD if done else MUTED)
		(_ach_desc[a["id"]] as Label).text = a["desc"]
	_refresh_partida()


## primer toque: pide confirmar; el segundo borra la partida y recarga la escena
func _on_reset_pressed() -> void:
	if not _reset_armed:
		_reset_armed = true
		_reset_btn.text = "¿Seguro? Toca otra vez para borrar"
		return
	GameState.reset_progress()
	get_tree().reload_current_scene()


## ---------------- sheet: banco de trabajo ----------------

func _build_sheet_upgrades() -> void:
	sheet_upgrades = _sheet_panel("Banco de trabajo")
	var vb: VBoxContainer = sheet_upgrades.get_meta("content")

	piece_grid_box = HBoxContainer.new()
	piece_grid_box.add_theme_constant_override("separation", 4)
	vb.add_child(piece_grid_box)

	upgrade_list_box = VBoxContainer.new()
	upgrade_list_box.add_theme_constant_override("separation", 4)
	vb.add_child(upgrade_list_box)


func _render_pieces() -> void:
	for c in piece_grid_box.get_children():
		c.queue_free()
	for k in GameState.PIECE_ORDER:
		var def: Dictionary = GameState.PIECE_TYPES[k]
		var cur: int = int(floor(GameState.pieces[k]))
		var cost := GameState.craft_cost_for(k)
		var full: bool = cur >= def["cap"]
		var card := VBoxContainer.new()
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var panel := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = PANEL2
		sb.corner_radius_top_left = 12
		sb.corner_radius_top_right = 12
		sb.corner_radius_bottom_left = 12
		sb.corner_radius_bottom_right = 12
		sb.content_margin_left = 6
		sb.content_margin_right = 6
		sb.content_margin_top = 5
		sb.content_margin_bottom = 5
		panel.add_theme_stylebox_override("panel", sb)
		var inner := VBoxContainer.new()
		panel.add_child(inner)
		var head := HBoxContainer.new()
		head.add_theme_constant_override("separation", 6)
		# alto par: con los 23 px que pide la etiqueta, un icono de 18 queda
		# a medio píxel del centro de la fila
		head.custom_minimum_size.y = 24
		var head_icon := TextureRect.new()
		head_icon.texture = Icons.get_tex(def["icon"], self)
		head_icon.custom_minimum_size = Vector2(18, 18)
		head_icon.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		head_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		head_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		head.add_child(head_icon)
		var icon_label := Label.new()
		icon_label.text = def["name"]
		icon_label.add_theme_font_size_override("font_size", FS_LABEL)
		head.add_child(icon_label)
		inner.add_child(head)
		var cnt_label := Label.new()
		cnt_label.text = "%d / %d" % [cur, def["cap"]]
		cnt_label.add_theme_font_size_override("font_size", FS_ITEM)
		inner.add_child(cnt_label)
		var btn := Button.new()
		btn.text = "Completo" if full else ("Forjar +%d · %s W" % [GameState.PIECE_CRAFT_BATCH, fmt(cost)])
		btn.disabled = full
		# proporción de chip: dentro de una tarjeta pequeña, con el relleno de
		# botón se comía la mitad del alto
		_style_chip(btn)
		btn.pressed.connect(func():
			if GameState.craft_piece(k):
				_render_pieces()
		)
		inner.add_child(btn)
		card.add_child(panel)
		piece_grid_box.add_child(card)


## Mejoras. La lista puede crecer, así que lo que no cabe en la primera
## página (donde están también las piezas) pasa a páginas siguientes.
func _render_upgrades() -> void:
	for c in upgrade_list_box.get_children():
		c.queue_free()
	var pages: Array = sheet_upgrades.get_meta("pages")
	while pages.size() > 1:
		(pages.pop_back() as Control).queue_free()

	var total := GameState.upgrades.size()
	# si hay más de una página aparece la fila de flechas y la primera pierde
	# alto, así que cabe una mejora menos
	var first := UPGRADES_FIRST_PAGE if total <= UPGRADES_FIRST_PAGE else UPGRADES_FIRST_PAGE - 1
	var box: VBoxContainer = upgrade_list_box
	for i in total:
		if i >= first:
			var into := (i - first) % UPGRADES_PER_PAGE
			if into == 0:
				var part := (i - first) / UPGRADES_PER_PAGE + 2
				var pg := _add_page(sheet_upgrades)
				pg.add_child(_page_title("Mejoras · página %d" % part))
				box = VBoxContainer.new()
				box.add_theme_constant_override("separation", GAP_SM)
				pg.add_child(box)
				var fill := Control.new()
				fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
				pg.add_child(fill)
		box.add_child(_upgrade_row(i))
	_go_page(sheet_upgrades, int(sheet_upgrades.get_meta("page_idx", 0)))


func _upgrade_row(i: int) -> Control:
		var ph := GameState.phase_index()
		var u: Dictionary = GameState.upgrades[i]
		var locked: bool = u.get("minPhase", 0) > 0 and ph < u["minPhase"]
		var cost := GameState.upgrade_cost(u)
		var panel := PanelContainer.new()
		var sb := StyleBoxFlat.new()
		sb.bg_color = PANEL2
		sb.corner_radius_top_left = 14
		sb.corner_radius_top_right = 14
		sb.corner_radius_bottom_left = 14
		sb.corner_radius_bottom_right = 14
		sb.content_margin_left = 8
		sb.content_margin_right = 8
		sb.content_margin_top = 5
		sb.content_margin_bottom = 5
		panel.add_theme_stylebox_override("panel", sb)
		panel.modulate = Color(1, 1, 1, 0.88) if locked else Color.WHITE
		var row := HBoxContainer.new()
		panel.add_child(row)
		var info := VBoxContainer.new()
		info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(info)
		var title_l := Label.new()
		title_l.text = u["name"] + (" (bloqueado)" if locked else "")
		title_l.add_theme_font_size_override("font_size", FS_ITEM)
		info.add_child(title_l)
		var desc_l := Label.new()
		desc_l.text = u["desc"]
		desc_l.add_theme_font_size_override("font_size", FS_SMALL)
		desc_l.add_theme_color_override("font_color", MUTED)
		info.add_child(desc_l)
		var level_l := Label.new()
		level_l.text = "Nivel %d" % int(u["level"])
		level_l.add_theme_font_size_override("font_size", FS_SMALL)
		level_l.add_theme_color_override("font_color", ACCENT2)
		info.add_child(level_l)
		var buy_btn := Button.new()
		buy_btn.text = "Bloqueado" if locked else (fmt(cost) + " W")
		buy_btn.disabled = locked
		buy_btn.custom_minimum_size = Vector2(90, 0)
		buy_btn.pressed.connect(func():
			if GameState.buy_upgrade(i):
				_juice(watts_label)
				_render_upgrades()
				toast("¡Pieza montada en el taller!")
		)
		row.add_child(buy_btn)
		return panel


## ---------------- sheet: mesa de diseño ----------------

## Deja un botón con aspecto de chip: alto y relleno de opción, no de acción.
func _style_chip(btn: Button) -> void:
	for kind in ["normal", "hover", "pressed", "disabled", "focus"]:
		btn.add_theme_stylebox_override(kind, UITheme.chip_style(kind))
	btn.add_theme_font_size_override("font_size", FS_SMALL)
	# el icono 3D mide 96 px: se limita por tema, no con expand_icon, que no
	# cuenta para el tamaño mínimo y dejaba el candado reducido a nada en un
	# botón que se ciñe a su texto
	btn.add_theme_constant_override("icon_max_width", 16)
	btn.add_theme_constant_override("h_separation", 5)
	btn.vertical_icon_alignment = VERTICAL_ALIGNMENT_CENTER
	# el gris de botón deshabilitado del tema es casi el del texto normal
	btn.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.3))


func _chip_row(options: Array, selected: String, on_pick: Callable) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 6)
	for opt in options:
		var id: String = opt[0]
		var label: String = opt[1]
		var locked: bool = opt.size() > 2 and opt[2]
		var btn := Button.new()
		btn.text = label
		btn.icon = Icons.get_tex("lock", self) if locked else null
		btn.toggle_mode = true
		btn.button_pressed = id == selected
		btn.disabled = locked
		btn.set_meta("id", id)
		_style_chip(btn)
		btn.pressed.connect(func():
			for c in row.get_children():
				c.button_pressed = (c == btn)
			on_pick.call(id)
		)
		row.add_child(btn)
	return row


func _build_sheet_editor() -> void:
	sheet_editor = _sheet_panel("Mesa de diseño", 440.0)
	var vb: VBoxContainer = sheet_editor.get_meta("content")

	_add_section(vb, "Caja")
	vol_slider = HSlider.new()
	vol_slider.min_value = 1
	vol_slider.max_value = 100
	vol_slider.step = 1
	vol_slider.value = 20
	vol_slider.value_changed.connect(func(_v):
		_update_slider_labels()
		_clamp_driver_count()
		_recompute_stats()
	)
	var box_form := _form_grid(vb)
	vol_val_label = _slider_field(box_form, "Volumen interno", vol_slider)

	thick_slider = HSlider.new()
	thick_slider.min_value = 2
	thick_slider.max_value = 30
	thick_slider.step = 1
	thick_slider.value = 8
	thick_slider.value_changed.connect(func(_v):
		_update_slider_labels()
		_clamp_driver_count()
		_recompute_stats()
	)
	thick_val_label = _slider_field(box_form, "Grosor de pared", thick_slider)

	_add_section(vb, "Tipo de caja")
	box_type_chips = _chip_row([
		["sellada", "Sellada"], ["bassreflex", "Bass-reflex"], ["bandpass", "Bandpass"]
	], box_type, func(id):
		box_type = id
		_recompute_stats()
	)
	vb.add_child(box_type_chips)

	_add_section(vb, "Material")
	material_chips = _chip_row([
		["carton", "Cartón"], ["mdf", "MDF"], ["contrachapado", "Contrachapado"], ["carbono", "Fibra de carbono"]
	], material, func(id):
		material = id
		_recompute_stats()
	)
	vb.add_child(material_chips)

	_add_section(vb, "Tamaño de driver")
	driver_size_chips = HBoxContainer.new()
	driver_size_chips.add_theme_constant_override("separation", 6)
	vb.add_child(driver_size_chips)

	_add_section(vb, "Número de drivers")
	var stepper := HBoxContainer.new()
	stepper.add_theme_constant_override("separation", 8)
	vb.add_child(stepper)
	var minus_btn := Button.new()
	minus_btn.text = "−"
	minus_btn.custom_minimum_size = Vector2(30, 30)
	minus_btn.pressed.connect(func():
		if driver_count > 1:
			driver_count -= 1
			_clamp_driver_count()
			_recompute_stats()
	)
	stepper.add_child(minus_btn)
	driver_count_label = Label.new()
	driver_count_label.text = "1"
	# al tamaño del resto del formulario, no al de una cifra de cabecera, y
	# con ancho fijo para que los botones no se muevan al pasar de 9 a 10
	driver_count_label.add_theme_font_size_override("font_size", FS_ITEM)
	driver_count_label.custom_minimum_size = Vector2(28, 0)
	driver_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	driver_count_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	stepper.add_child(driver_count_label)
	var plus_btn := Button.new()
	plus_btn.text = "+"
	plus_btn.custom_minimum_size = Vector2(30, 30)
	plus_btn.pressed.connect(func():
		var max_allowed := GameState.max_drivers_for(_liters_from_slider(vol_slider.value), driver_size_id)
		if driver_count < max_allowed:
			driver_count += 1
			_clamp_driver_count()
			_recompute_stats()
	)
	stepper.add_child(plus_btn)
	driver_cap_label = Label.new()
	driver_cap_label.add_theme_font_size_override("font_size", FS_SMALL)
	driver_cap_label.add_theme_color_override("font_color", MUTED)
	vb.add_child(driver_cap_label)

	# página 2: estadísticas, pedido y botón de fabricar
	var p1 := _add_page(sheet_editor)

	_add_section(p1, "Medidas del modelo")
	_margin_hint_label = Label.new()
	_margin_hint_label.add_theme_font_size_override("font_size", FS_SMALL)
	_margin_hint_label.add_theme_color_override("font_color", MUTED)
	_margin_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	p1.add_child(_margin_hint_label)
	var stat_form := _form_grid(p1)
	for stat_def in [["spl", "SPL (potencia)"], ["bass", "Graves"], ["pure", "Pureza"], ["eff", "Eficiencia"]]:
		var made := _meter_row(stat_form, stat_def[1])
		stat_bars[stat_def[0]] = made[0]
		stat_labels[stat_def[0]] = made[1]

	_add_section(p1, "Piezas necesarias")
	req_box = GridContainer.new()
	req_box.columns = 4
	req_box.add_theme_constant_override("h_separation", GAP_SM)
	p1.add_child(req_box)

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	p1.add_child(spacer)

	var hint_l := Label.new()
	hint_l.text = "El volumen de la caja limita cuántos drivers caben. Cada modelo consume piezas del banco de soldar."
	hint_l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hint_l.add_theme_font_size_override("font_size", FS_SMALL)
	hint_l.add_theme_color_override("font_color", MUTED)
	p1.add_child(hint_l)

	build_btn = Button.new()
	build_btn.custom_minimum_size = Vector2(0, 44)
	build_btn.pressed.connect(_on_build_pressed)
	p1.add_child(build_btn)
	build_cost_label = Label.new()
	build_cost_label.visible = false
	p1.add_child(build_cost_label)

	# páginas 3 en adelante: modelos fabricados, repartidos por _render_models_list
	_render_models_list()


## Fila de deslizador: etiqueta, barra de ancho fijo y valor. Devuelve el valor.
func _slider_field(grid: GridContainer, text: String, sl: HSlider) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", MUTED)
	l.add_theme_font_size_override("font_size", FS_LABEL)
	grid.add_child(l)
	sl.custom_minimum_size = Vector2(260, 0)
	sl.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(sl)
	var v := Label.new()
	v.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	v.add_theme_font_size_override("font_size", FS_LABEL)
	grid.add_child(v)
	return v


## Medidor en una línea: etiqueta, barra que se estira y cifra. Devuelve [barra, cifra].
func _meter_row(grid: GridContainer, text: String) -> Array:
	var l := Label.new()
	l.text = text
	l.add_theme_color_override("font_color", MUTED)
	l.add_theme_font_size_override("font_size", FS_LABEL)
	grid.add_child(l)
	var bar := ProgressBar.new()
	bar.min_value = 0
	bar.max_value = 100
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(260, 10)
	bar.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	bar.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	grid.add_child(bar)
	var n := Label.new()
	n.text = "0"
	n.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	n.add_theme_font_size_override("font_size", FS_LABEL)
	grid.add_child(n)
	return [bar, n]


## Rótulo de sección dentro de una página: el texto y, desde donde acaba
## hasta el borde derecho, una línea que marca el corte sin gastar aire.
func _add_section(parent: Control, text: String) -> void:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", GAP_MD)
	hb.add_child(_section_title(text))
	var r := _rule()
	r.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(r)
	parent.add_child(hb)


## Título de una página que es una lista entera (modelos, mejoras): va
## centrado como el de la hoja. Los rótulos de sección de un formulario se
## quedan a la izquierda, que es donde empiezan sus filas.
func _page_title(text: String) -> Control:
	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", GAP_MD)
	var left := _rule()
	left.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(left)
	hb.add_child(_section_title(text))
	var right := _rule()
	right.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	hb.add_child(right)
	return hb


func _liters_from_slider(v: float) -> float:
	var l: float = round(pow(v / 100.0, 1.6) * 490.0 + 0.5 * 10.0) / 10.0
	return l if l > 0.0 else 0.5


func _update_slider_labels() -> void:
	vol_val_label.text = str(_liters_from_slider(vol_slider.value)) + " L"
	thick_val_label.text = str(int(thick_slider.value)) + " mm"


func _render_driver_size_chips() -> void:
	var unlocked := GameState.unlocked_driver_sizes()
	var unlocked_ids: Array = []
	for d in unlocked:
		unlocked_ids.append(d["id"])
	if not unlocked_ids.has(driver_size_id):
		driver_size_id = unlocked_ids[unlocked_ids.size() - 1]
	for c in driver_size_chips.get_children():
		c.queue_free()
	for d in GameState.DRIVER_SIZES:
		var locked: bool = not unlocked_ids.has(d["id"])
		var btn := Button.new()
		btn.text = d["label"]
		btn.icon = Icons.get_tex("lock", self) if locked else null
		btn.toggle_mode = true
		btn.button_pressed = d["id"] == driver_size_id
		btn.disabled = locked
		_style_chip(btn)
		var id: String = d["id"]
		btn.pressed.connect(func():
			for c in driver_size_chips.get_children():
				c.button_pressed = false
			btn.button_pressed = true
			driver_size_id = id
			_recompute_stats()
		)
		driver_size_chips.add_child(btn)


func _clamp_driver_count() -> int:
	var liters := _liters_from_slider(vol_slider.value)
	var max_allowed := GameState.max_drivers_for(liters, driver_size_id)
	if driver_count > max_allowed:
		driver_count = max_allowed
	if driver_count < 1:
		driver_count = 1
	driver_count_label.text = str(driver_count)
	var size_label: String = GameState._driver_size_by_id(driver_size_id)["label"]
	var unit := "driver" if max_allowed == 1 else "drivers"
	driver_cap_label.text = "Caben hasta %d %s de %s en este volumen" % [max_allowed, unit, size_label]
	return max_allowed


func _box_label(v: String) -> String:
	return GameState.BOX_LABELS.get(v, v)


func _mat_label(v: String) -> String:
	return GameState.MATERIAL_LABELS.get(v, v)


func _current_cfg() -> Dictionary:
	var liters := _liters_from_slider(vol_slider.value)
	return {
		"liters": liters, "thick": int(thick_slider.value), "boxType": box_type, "material": material,
		"driverCount": driver_count, "driverSizeId": driver_size_id,
		"boxLabel": _box_label(box_type), "materialLabel": _mat_label(material),
	}


func _recompute_stats() -> void:
	_clamp_driver_count()
	var cfg := _current_cfg()
	last_stats = GameState.compute_stats(cfg)
	var margin: float = GameState.margin_of_error()
	if _margin_hint_label != null:
		_margin_hint_label.text = ("Estimado, ± %d sin medir en la cabina de escucha" % int(margin)) \
			if margin > 0.0 else "Medido con la cabina de escucha: valores exactos."
	for k in last_stats:
		if stat_bars.has(k):
			(stat_bars[k] as ProgressBar).value = last_stats[k]
			if margin > 0.0:
				var rg: Array = GameState.stat_range(last_stats[k])
				(stat_labels[k] as Label).text = "%d–%d" % [rg[0], rg[1]]
			else:
				(stat_labels[k] as Label).text = str(last_stats[k])

	var check := GameState.can_build(cfg)
	build_btn.text = "Fabricar modelo (coste: %s W)" % fmt(check["cost"]["watts"])
	build_btn.disabled = not check["ok"]

	for c in req_box.get_children():
		c.queue_free()
	var piece_names := {"conos": "Conos", "imanes": "Imanes", "bobinas": "Bobinas", "paneles": "Paneles"}
	for k in check["cost"]["pieces"]:
		var need: float = check["cost"]["pieces"][k]
		var have: int = int(floor(GameState.pieces[k]))
		var short: bool = have < need
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", UITheme.slot_style(short))
		card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cell := VBoxContainer.new()
		cell.add_theme_constant_override("separation", 0)
		card.add_child(cell)
		var l := Label.new()
		l.text = piece_names[k]
		l.add_theme_font_size_override("font_size", FS_SMALL)
		l.add_theme_color_override("font_color", BAD if short else MUTED)
		cell.add_child(l)
		var v := Label.new()
		v.text = "%d / %d" % [have, int(need)]
		v.add_theme_font_size_override("font_size", FS_ITEM)
		v.add_theme_color_override("font_color", BAD if short else TEXT)
		cell.add_child(v)
		req_box.add_child(card)


func _on_build_pressed() -> void:
	var cfg := _current_cfg()
	var check := GameState.can_build(cfg)
	if not check["ok"]:
		var locked: String = String(check.get("locked", ""))
		toast(locked if locked != "" else "Faltan piezas o W", true)
		return
	var model := GameState.build_model(cfg)
	if model.is_empty():
		return
	_render_models_list()
	toast("¡Modelo fabricado! +%s W/s · +%s reputación" % [str(model["wps"]), fmt(model["repGain"])])
	_recompute_stats()


## Modelos fabricados. La lista crece sin límite, así que se reparte en
## tantas páginas como hagan falta, cada una del alto libre de la pestaña.
func _render_models_list() -> void:
	# fuera las páginas de modelos de la vez anterior
	var pages: Array = sheet_editor.get_meta("pages")
	while pages.size() > EDITOR_PAGES_FIXED:
		(pages.pop_back() as Control).queue_free()

	if GameState.models.is_empty():
		var pg := _add_page(sheet_editor)
		pg.add_child(_page_title("Modelos fabricados"))
		var l := Label.new()
		l.text = "Aún no has fabricado ningún modelo.\nDiseña uno en la página 1 y fabrícalo en la 2."
		l.add_theme_font_size_override("font_size", FS_SMALL)
		l.add_theme_color_override("font_color", MUTED)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		l.size_flags_vertical = Control.SIZE_EXPAND_FILL
		pg.add_child(l)
	else:
		var rev: Array = GameState.models.duplicate()
		rev.reverse()
		var total := int(ceil(float(rev.size()) / float(MODELS_PER_PAGE)))
		for part in total:
			var pg := _add_page(sheet_editor)
			var head := "Modelos fabricados"
			if total > 1:
				head += " · %d de %d" % [part + 1, total]
			pg.add_child(_page_title(head))
			var box := VBoxContainer.new()
			box.add_theme_constant_override("separation", GAP_SM)
			pg.add_child(box)
			for i in range(part * MODELS_PER_PAGE, mini((part + 1) * MODELS_PER_PAGE, rev.size())):
				var m: Dictionary = rev[i]
				var idx: int = GameState.models.size() - 1 - i
				var card_col := VBoxContainer.new()
				var card := PanelContainer.new()
				card.add_theme_stylebox_override("panel", UITheme.slot_style(false))
				var row := HBoxContainer.new()
				card.add_child(row)
				var name_l := Label.new()
				name_l.text = m["name"]
				name_l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
				name_l.add_theme_font_size_override("font_size", FS_LABEL)
				row.add_child(name_l)
				var wps_l := Label.new()
				wps_l.text = "+%s W/s" % str(m["wps"])
				wps_l.add_theme_font_size_override("font_size", FS_LABEL)
				wps_l.add_theme_color_override("font_color", ACCENT)
				row.add_child(wps_l)
				card_col.add_child(card)

				var stats_l := Label.new()
				stats_l.add_theme_font_size_override("font_size", FS_SMALL)
				stats_l.add_theme_color_override("font_color", MUTED)
				var measured: bool = bool(m.get("measured", false))
				var st: Dictionary = m["stats"]
				if measured:
					stats_l.text = "SPL %d · Graves %d · Pureza %d · Efic %d — medido" % [st["spl"], st["bass"], st["pure"], st["eff"]]
				else:
					var margin: float = GameState.margin_of_error()
					var parts: Array = []
					for k in ["spl", "bass", "pure", "eff"]:
						if margin > 0.0:
							var rg: Array = GameState.stat_range(st[k])
							parts.append("%d–%d" % [rg[0], rg[1]])
						else:
							parts.append(str(st[k]))
					stats_l.text = "SPL/Graves/Pureza/Efic: %s — sin medir" % ", ".join(parts)
				card_col.add_child(stats_l)

				if not measured:
					var measure_btn := Button.new()
					measure_btn.text = "Medir en la cabina de escucha"
					measure_btn.disabled = GameState.station_busy("escucha")
					measure_btn.pressed.connect(func():
						if GameState.start_measure(idx):
							toast("Midiendo modelo…")
						else:
							toast("La cabina ya está ocupada", true)
						_render_models_list()
					)
					_style_chip(measure_btn)
					card_col.add_child(measure_btn)

				var series_check := GameState.can_build(m["cfg"])
				var series_btn := Button.new()
				series_btn.text = "Fabricar en serie (%s W)" % fmt(series_check["cost"]["watts"])
				series_btn.disabled = GameState.station_busy("linea") or not series_check["ok"]
				series_btn.pressed.connect(func():
					if GameState.start_series(idx):
						toast("La línea está montando otra unidad…")
					else:
						toast("Faltan piezas o W, o la línea está ocupada", true)
					_render_models_list()
				)
				_style_chip(series_btn)
				card_col.add_child(series_btn)

				var auto_btn := Button.new()
				var is_auto: bool = GameState.series_auto == idx
				auto_btn.text = "Serie automática: " + ("SÍ — repite hasta que falten piezas o W" if is_auto else "NO")
				auto_btn.pressed.connect(func():
					GameState.set_series_auto(-1 if is_auto else idx)
					toast("La línea repetirá este modelo sola" if not is_auto else "Serie automática parada")
					_render_models_list()
				)
				_style_chip(auto_btn)
				card_col.add_child(auto_btn)

				var dismantle_btn := Button.new()
				dismantle_btn.text = "Desmontar (60% de las piezas, sin paneles)"
				dismantle_btn.disabled = GameState.station_busy("escucha")
				dismantle_btn.pressed.connect(func():
					var refund: Dictionary = GameState.dismantle_model(idx)
					if refund.is_empty() and GameState.station_busy("escucha"):
						toast("La cabina está midiendo: espera a que termine", true)
						return
					var parts: Array = []
					var names := {"conos": "conos", "imanes": "imanes", "bobinas": "bobinas"}
					for k in refund:
						parts.append("%d %s" % [refund[k], names.get(k, k)])
					toast("Desmontado: " + (", ".join(parts) if not parts.is_empty() else "nada recuperado"))
					_render_models_list()
				)
				_style_chip(dismantle_btn)
				card_col.add_child(dismantle_btn)

				box.add_child(card_col)
			var fill := Control.new()
			fill.size_flags_vertical = Control.SIZE_EXPAND_FILL
			pg.add_child(fill)

	# la página en curso puede haber desaparecido al encoger la lista
	_go_page(sheet_editor, int(sheet_editor.get_meta("page_idx", 0)))
