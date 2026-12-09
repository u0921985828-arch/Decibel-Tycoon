extends RefCounted
## Estilo visual de la interfaz: fuente, paleta, escalas y el Theme que
## hereda todo el HUD. Es la única fuente de verdad: ui.gd no define
## colores ni tamaños propios. Documentación en docs/ESTILO_UI.md.

# ---------- Paleta ----------
## Fondos: del más oscuro (carga) al más claro (botones y filas).
const BG := Color8(0x0b, 0x0c, 0x10)
const PANEL := Color8(0x17, 0x19, 0x22)
const PANEL2 := Color8(0x1f, 0x22, 0x30)
const LINE := Color8(0x2c, 0x30, 0x42)

## Texto.
const TEXT := Color(1, 1, 1, 0.92)
## Contraste medido (WCAG) sobre la placa al 85 % sobre pared clara: ≥ 5.9.
const TEXT_MUTED := Color8(0xb8, 0xbd, 0xcc)
const TEXT_HINT := Color8(0xc4, 0xc9, 0xd6)

## Acentos con significado fijo: nunca se usan para decorar.
const WATTS := Color8(0xff, 0xb0, 0x20)   # dinero (W)
const REP := Color8(0x3e, 0xc1, 0xff)     # reputación y diseño
const GOOD := Color8(0x4a, 0xde, 0x80)    # logrado, comprado, activo
const BAD := Color8(0xff, 0x8a, 0x8a)     # faltan W, error, peligro (aclarado para texto)

## Paleta de piezas (iconos y chips), una por tipo.
const PIECE := {
	"imanes": Color8(0xd9, 0x42, 0x3f),
	"conos": Color8(0x8a, 0x94, 0xa6),
	"bobinas": Color8(0xe0, 0x8a, 0x3a),
	"paneles": Color8(0xb9, 0x7a, 0x3f),
}

# ---------- Tipografía ----------
## Familia: primera disponible en el sistema; si ninguna existe, Godot usa
## su fuente por defecto. Así no hay ficheros de fuente en el proyecto.
## Fuentes incluidas en assets/fonts (SIL OFL 1.1; textos de licencia junto a cada fuente).
## Cuerpo: Inter. Titulares y cifras: Bebas Neue.
const FONT_BODY_PATH := "res://assets/fonts/Inter-Regular.otf"
const FONT_DISPLAY_PATH := "res://assets/fonts/BebasNeue-Regular.ttf"
## Variación de tema para titulares; úsala con label.theme_type_variation = "DisplayLabel".
const DISPLAY_VARIATION := "DisplayLabel"

## Escala: solo estos tamaños. Texto nuevo usa uno de ellos.
const FS_DISPLAY := 36
const FS_VALUE := 26
const FS_TITLE := 26
## Subtítulo de sección: Bebas, entre el título de la hoja y el cuerpo.
const FS_SUBTITLE := 21
const FS_ITEM := 20
const FS_BODY := 19
const FS_LABEL := 18
const FS_SMALL := 17
const FS_CAPTION := 15

# ---------- Forma y espaciado ----------
const RADIUS_SHEET := 18
const RADIUS_CTRL := 10
const ICON_SM := 18
const ICON_MD := 22
const GAP_SM := 4
const GAP_MD := 8
const GAP_LG := 12
## Relleno de las hojas (fuera del contenido): horizontal y vertical.
const SHEET_PAD_X := 12
const SHEET_PAD_Y := 8


## Casillas del hotbar: translúcidas y oscuras; la activa sube el borde.
const SLOT_BG := Color(0.07, 0.08, 0.1, 0.62)
const SLOT_BORDER := Color(1, 1, 1, 0.14)
const SLOT_BORDER_ON := Color(1, 1, 1, 0.75)
## Sombra de texto sobre el mundo 3D (legibilidad sin fondo).
## Línea de separación de 1 px: marca el corte entre bloques sin gastar
## aire. Clara sobre la placa oscura, discreta frente al texto.
const RULE := Color(1, 1, 1, 0.10)

const TEXT_SHADOW := Color(0, 0, 0, 0.6)
## Teclas en caja: fondo oscuro, letra clara.
const KEYCAP_BG := Color(0.12, 0.13, 0.17, 0.85)


static func slot_style(active: bool) -> StyleBoxFlat:
	var sb := _box(SLOT_BG, 6, SLOT_BORDER_ON if active else SLOT_BORDER, 4, 4)
	return sb


## Tirador de deslizador: rectángulo blanco pequeño.
static func _knob(color: Color) -> ImageTexture:
	var img := Image.create(8, 14, false, Image.FORMAT_RGBA8)
	img.fill(color)
	return ImageTexture.create_from_image(img)


## Pestaña: la activa lleva fondo gris claro; las demás, transparente.
static func tab_style(active: bool) -> StyleBoxFlat:
	return _box(Color(1, 1, 1, 0.12) if active else Color(0, 0, 0, 0), 6, Color(0, 0, 0, 0), 12, 2)


## Botón de tecla: gris medio, plano, redondeado; tecla centrada en blanco.
## Tecla física: cara clara, canto inferior oscuro y grueso como el lateral
## de un keycap, brillo arriba y sombra proyectada debajo. Sin el canto
## parecía una etiqueta, no una tecla.
## Chip de opción (tipo de caja, material, tamaño de driver): más bajo y
## más estrecho que un botón normal. Son una lista de opciones, no acciones,
## y con el relleno de botón ocupaban media hoja.
static func chip_style(kind: String) -> StyleBoxFlat:
	match kind:
		"hover": return _box(PANEL2.lightened(0.08), 7, LINE, 9, 2)
		"pressed": return _box(PANEL.darkened(0.1), 7, WATTS, 9, 2)
		# bloqueado: hundido y sin borde visible, para que no se confunda con
		# una opción elegible, que es lo que parecía con el borde de LINE
		"disabled": return _box(Color(0.05, 0.055, 0.07, 0.85), 7, Color(1, 1, 1, 0.05), 9, 2)
		"focus": return _box(Color(0, 0, 0, 0), 7, REP, 9, 2)
		_: return _box(PANEL2, 7, LINE, 9, 2)


static func keybind_style() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color8(0x4a, 0x4d, 0x58)
	sb.set_corner_radius_all(7)
	# el canto: abajo grueso y oscuro, arriba una línea clara de luz
	sb.border_color = Color(0, 0, 0, 0.45)
	sb.border_width_bottom = 4
	sb.border_width_left = 1
	sb.border_width_right = 1
	sb.border_width_top = 0
	sb.shadow_color = Color(0, 0, 0, 0.45)
	sb.shadow_size = 3
	sb.shadow_offset = Vector2(0, 2)
	# el canto de abajo ocupa 4 px, así que con el mismo margen arriba y
	# abajo el texto queda centrado en la cara, no en la tecla entera
	sb.content_margin_left = 7
	sb.content_margin_right = 7
	sb.content_margin_top = 2
	sb.content_margin_bottom = 3
	return sb


## Brillo de la cara superior del keycap: va dentro de la tecla, pegado
## arriba, para que la cara no sea un color plano.
static func keycap_gloss() -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = Color(1, 1, 1, 0.10)
	sb.corner_radius_top_left = 5
	sb.corner_radius_top_right = 5
	sb.corner_radius_bottom_left = 2
	sb.corner_radius_bottom_right = 2
	sb.set_content_margin_all(0)
	return sb


## Placa opaca tras el texto del HUD: legibilidad sobre la escena 3D sin
## tapar el juego con un fondo de color.
static func plate() -> StyleBoxFlat:
	var sb := _box(Color(0.04, 0.045, 0.06, 0.85), 10, Color(0, 0, 0, 0), 12, 8)
	return sb


static func _box(color: Color, radius: int, border: Color = Color(0, 0, 0, 0), pad_h: int = 12, pad_v: int = 6) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = color
	sb.set_corner_radius_all(radius)
	sb.border_color = border
	sb.set_border_width_all(1 if border.a > 0.0 else 0)
	sb.content_margin_left = pad_h
	sb.content_margin_right = pad_h
	sb.content_margin_top = pad_v
	sb.content_margin_bottom = pad_v
	return sb


## Construye el Theme completo. Se llama una vez desde ui.gd y se asigna a la raíz.
static func build() -> Theme:
	var t := Theme.new()
	var body: Font = load(FONT_BODY_PATH)
	var display: Font = load(FONT_DISPLAY_PATH)
	t.default_font = body
	t.default_font_size = FS_BODY
	t.set_type_variation(DISPLAY_VARIATION, "Label")
	t.set_font("font", DISPLAY_VARIATION, display)

	# Etiquetas
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_shadow_color", "Label", TEXT_SHADOW)
	t.set_constant("shadow_offset_x", "Label", 1)
	t.set_constant("shadow_offset_y", "Label", 1)
	t.set_font_size("font_size", "Label", FS_BODY)

	# Botones: tres estados sobre PANEL2 con borde sutil; deshabilitado atenuado.
	t.set_stylebox("normal", "Button", _box(PANEL2, RADIUS_CTRL, LINE))
	t.set_stylebox("hover", "Button", _box(PANEL2.lightened(0.08), RADIUS_CTRL, LINE))
	t.set_stylebox("pressed", "Button", _box(PANEL.darkened(0.1), RADIUS_CTRL, WATTS))
	t.set_stylebox("disabled", "Button", _box(PANEL, RADIUS_CTRL, LINE))
	t.set_stylebox("focus", "Button", _box(Color(0, 0, 0, 0), RADIUS_CTRL, REP))
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", TEXT)
	t.set_color("font_pressed_color", "Button", WATTS)
	t.set_color("font_disabled_color", "Button", TEXT_MUTED)
	t.set_font_size("font_size", "Button", FS_LABEL)

	# Paneles de hoja
	t.set_stylebox("panel", "Panel", _box(PANEL, RADIUS_SHEET, Color(0, 0, 0, 0), SHEET_PAD_X, SHEET_PAD_Y))

	# Sliders: pista gris estrecha y tirador blanco (patrón de ajustes de referencia)
	var track := StyleBoxFlat.new()
	track.bg_color = Color8(0x5a, 0x5e, 0x6c)
	track.set_corner_radius_all(2)
	track.content_margin_top = 2
	track.content_margin_bottom = 2
	var fill := StyleBoxFlat.new()
	fill.bg_color = Color8(0x8a, 0x8f, 0xa3)
	fill.set_corner_radius_all(2)
	fill.content_margin_top = 2
	fill.content_margin_bottom = 2
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	t.set_icon("grabber", "HSlider", _knob(Color.WHITE))
	t.set_icon("grabber_highlight", "HSlider", _knob(Color.WHITE))
	t.set_icon("grabber_disabled", "HSlider", _knob(TEXT_MUTED))

	# Barras de desplazamiento: discretas
	var scroll := StyleBoxFlat.new()
	scroll.bg_color = LINE
	scroll.set_corner_radius_all(3)
	t.set_stylebox("scroll", "VScrollBar", _box(Color(0, 0, 0, 0), 3))
	t.set_stylebox("grabber", "VScrollBar", scroll)
	t.set_stylebox("grabber_highlight", "VScrollBar", scroll)
	return t
