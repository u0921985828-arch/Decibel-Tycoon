# Estudio de tamaños de texto de la UI

Base de medida: resolución de diseño 1280×720 (`project.godot`, `stretch/mode=canvas_items`).
Todos los tamaños son px a 720p; a 1080p se escalan ×1.5. Capturas de referencia:
`/tmp/claude-0/s/947254772568/scratchpad/sheet_upgrades.png` y `sheet_menu.png`.

## 1. Inventario actual

| Escala | px | Uso real en el código |
|---|---|---|
| FS_DISPLAY | 30 | Cifra de W del HUD (Bebas) |
| FS_VALUE | 20 | Precio de mejora, contador de driver |
| FS_TITLE | 20 | Títulos de hoja, botón × (Bebas) |
| FS_ITEM | 15 | Nombre de pieza (contador de piezas) |
| FS_BODY | 14 | Texto base, toast, prompt, WPS, título de modelos |
| FS_LABEL | 13 | Pestañas, etiquetas de filas, botones, guía, hint |
| FS_SMALL | 12 | Descripciones de mejora, nivel, menú, fase, nota de caja |
| FS_CAPTION | 11 | Hint de mirar/correr, debug, nota de cajas de colisión |

## 2. Qué se lee mal hoy (observado en las capturas)

- **Descripciones de mejora** (FS_SMALL 12, gris `TEXT_MUTED`): son información de decisión ("+1 W por giro") y son lo que más cuesta leer.
- **Hints de pantalla** (FS_CAPTION 11): "deslizar aquí para mirar" y el debug quedan pequeños sobre el mundo 3D.
- **Bebas Neue** solo tiene mayúsculas y cap-height bajo: a igual px parece ~15 % menor que Inter. Los títulos a 20 se leen, pero el display no tiene margen.
- **Pestañas del menú** (FS_LABEL 13): inactivas en gris, correctas pero justas.
- **Desalineación**: cuatro escalas casi iguales (13/14/15) y dos de 11/12 que se usan para cosas distintas. Hay más escalas que roles.

## 3. Contraste (WCAG: normal ≥ 4.5, grande ≥ 3.0)

| Color | Sobre PANEL #171922 | Sobre PANEL2 #1f2230 | Sobre placa del mundo (estimado) |
|---|---|---|---|
| TEXT (blanco 92 %) | 14.9 | 13.5 | — |
| TEXT_HINT #a4a9bb | 7.5 | 6.8 | 4.3 |
| TEXT_MUTED #8a8fa3 | 5.5 | 4.9 | 3.1 |

Conclusión: el problema es de **tamaño**, no de color, dentro de las hojas. Sobre el mundo 3D, `TEXT_MUTED` no llega a 4.5: los hints ahí deben usar `TEXT_HINT` o más.

## 4. Propuesta de escala (un paso de +1 px en cada rol, Bebas +2)

| Escala | Actual | Propuesta | Rol |
|---|---|---|---|
| FS_DISPLAY | 30 | 32 | Cifra de W del HUD |
| FS_VALUE | 20 | 22 | Precio y contadores |
| FS_TITLE | 20 | 22 | Títulos de hoja (Bebas) |
| FS_ITEM | 15 | 16 | Nombre de pieza |
| FS_BODY | 14 | 15 | Cuerpo, prompt, toast |
| FS_LABEL | 13 | 14 | Pestañas, botones, filas |
| FS_SMALL | 12 | 13 | Descripciones, nivel, fase |
| FS_CAPTION | 11 | 12 | Solo hints no esenciales y debug |

Reglas:
1. **Ningún dato útil por debajo de 13 px.** Solo los hints de mundo y el debug van a 12.
2. **Descripciones de mejora pasan a FS_SMALL 13 con `TEXT_HINT`** (no `TEXT_MUTED`), para cumplir 4.5 sobre el panel.
3. **Hints sobre el mundo usan `TEXT_HINT` y placa**, nunca gris sin fondo.
4. **Los títulos Bebas suben a 22**, porque Bebas en mayúsculas necesita más px para igualar el cuerpo.

## 5. Riesgo de la propuesta

- Las hojas son de tamaño fijo (`SHEET_MAX_W 760`, `SHEET_MAX_H 440`). Subir todo +1 px puede desbordar la página 3 de la mesa de diseño con muchos modelos. Hay que recapturar esa página tras aplicarlo.
- Las filas de mejora tienen altura implícita; comprobar que no se corten.

## 6. Pendiente

- Aplicar la escala propuesta en `ui_theme.gd` (solo cambian las constantes FS_*).
- Recapturar `sheet_upgrades`, `sheet_menu` y `editor_p2` a 1280×720 y revisar desbordes.
- Medir de nuevo el contraste de los hints sobre el mundo con capturas reales (la placa es una estimación).
