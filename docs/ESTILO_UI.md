# Estilo UI de DeciBel Tycoon

Fuente de verdad: `scripts/ui_theme.gd`. Ningún control define colores ni tamaños propios.

## Tipografía
- Cuerpo: Inter (`assets/fonts/Inter-Regular.otf`), SIL OFL 1.1.
- Titulares y cifras: Bebas Neue (`assets/fonts/BebasNeue-Regular.ttf`), SIL OFL 1.1. Se aplica con `theme_type_variation = UITheme.DISPLAY_VARIATION`: cifra principal, títulos de hojas, subtítulos de sección y botón Menú.
- Licencias en `assets/fonts/OFL-*.txt`.
- Jerarquía: la familia separa los niveles. Bebas para título de hoja (`FS_TITLE` 22) y subtítulo de sección (`FS_SUBTITLE` 17, en mayúsculas, `TEXT_HINT`); Inter para todo lo demás. Así un subtítulo no se confunde con un nombre de elemento aunque midan parecido.
- Escala (solo estos tamaños): 32 cifra principal · 22 valores y títulos · 17 subtítulos · 16 nombres · 15 cuerpo · 14 etiquetas · 13 secundario · 12 pistas y depuración.
- Ningún dato útil baja de 13 px; 12 queda para pistas del mundo y depuración. Ver `docs/ESTUDIO_TAMANOS_TEXTO.md`.
- Texto sobre el mundo 3D lleva sombra 1 px (`TEXT_SHADOW`).

## Color
- Fondos: `BG` < `PANEL` < `PANEL2` < `LINE`.
- Texto: `TEXT` (principal), `TEXT_MUTED` (secundario), `TEXT_HINT` (pistas).
- Acentos con significado fijo: `WATTS` (ámbar, dinero), `REP` (cian, reputación y diseño), `GOOD` (logrado), `BAD` (faltan W o error).
- Piezas: `PIECE` (un color por tipo de pieza).

## Forma
- Radio: 18 hojas, 10 controles, 6 casillas.
- Casillas de herramienta: translúcidas (`SLOT_BG`), borde sutil; la activa sube a `SLOT_BORDER_ON`.
- Espaciado en múltiplos de 4 (`GAP_SM`, `GAP_MD`, `GAP_LG`).

## Patrones
- Contadores y cantidades: cifra blanca con sufijo en color de acento (p. ej. "3x" en ámbar).
- Teclas: caja oscura (`KEYCAP_BG`) con la letra; pista en cursiva o mayúsculas.
- Objetivos: icono circular de color + título + detalle en una línea.
- Brújula: franja fina arriba, letras en `TEXT_MUTED`.

## Menús de ajustes
- Panel translúcido oscuro sobre el juego atenuado; título centrado en negrita.
- Pestañas en fila: la activa con fondo gris claro (`tab_style(true)`).
- Deslizador: pista gris estrecha con tirador blanco (`_knob`).
- Interruptor: círculo blanco, sin texto de estado.
- Asignación de teclas: `keybind_style()` en dos columnas, tecla centrada.
- Ayuda bajo el control: cursiva gris (`TEXT_HINT`).

## Referencia
Capturas de Schedule I usadas como guía de patrones (hotbar translúcido, sombra de texto, teclas en caja, columna de objetivos, menús de ajustes). No se copia su paleta ni su marca.
