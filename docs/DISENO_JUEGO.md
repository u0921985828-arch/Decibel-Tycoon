# DeciBel Tycoon — Documento de diseño del juego

Documento maestro. Fija la idea, las mecánicas, la evolución y los planos.
El detalle por tema vive en los documentos enlazados; aquí está lo que no puede
cambiar sin decidirlo a propósito. Lo no implementado se marca **(diseñado)**.

| Tema | Documento de detalle |
|---|---|
| Componentes, rarezas, desguace, aparatos hallados | `docs/DISENO_COMPONENTES.md` |
| Puestos, herramientas, amueblado, niveles | `docs/DISENO_TALLER.md` |
| Pendientes y encargos en cola | `docs/PENDIENTE.md`, `ESTADO.md` |
| Estilo de interfaz y tamaños de texto | `docs/ESTILO_UI.md`, `docs/ESTUDIO_TAMANOS_TEXTO.md` |
| Crear la aplicación (Web, Android, PC, Mac) | `docs/EXPORTAR.md` |

---

## 1. La idea

**Un taller de altavoces, de la radio de bolsillo al muro de estadio.**
Empiezas en un taller descuidado con una dinamo y una manivela. Generas
energía (W), la gastas en mejoras, recoges chatarra y la desmontas, mejoras
componentes y, sobre todo, **diseñas y fabricas altavoces de verdad**: el
volumen de la caja, el grosor, el material, el tipo de caja y los conos
determinan unas estadísticas que se calculan con acústica real simplificada.

Es un *tycoon incremental en primera persona*: la economía crece sola, pero el
jugador decide qué construir, dónde gastar y cómo colocar el taller.

**Pilares**
1. **Un puesto, una decisión.** Un mueble que solo abre una hoja no merece
   sitio; lo que se decide allí depende de lo que hay en el puesto.
2. **El espacio es un recurso.** Los huecos de la sala son contados; montar un
   puesto compite con otro.
3. **Diseñar bien compensa.** Un modelo bien pensado, repetido en serie, rinde
   más que el azar.
4. **El taller cuenta una historia sin texto.** Empieza vacío y sucio y se va
   llenando y arreglando; los papeles de la guantera dan el hilo humano.
5. **Todo se ve y se mide.** Cada objeto del mundo tiene un tamaño real y sale
   de un plano (apartado 6).

## 2. Bucle de juego

```
 manivela / pasivo ──► W (energía) ──► mejoras, proyectos, herramientas, reformas
        ▲                                      │
        │                                      ▼
 reputación ◄── vender modelos ◄── diseñar y construir ◄── piezas ◄── desguace
        │                                      ▲                 (lotes, aparatos)
        └──────── desbloquea fases, tamaños de driver y materiales ┘
```

Ritmo: segundos (girar la dinamo), minutos (un proyecto, un desguace, un modelo),
horas (una fase). El progreso **continúa sin conexión** hasta `MAX_OFFLINE_SEC`
= 12 h.

## 3. Mecánicas

### 3.1 Energía (W) y fases
- **Manivela** (`click_station`): W por giro; mejoras `click` lo suben.
- **Pasivo**: W/s automático por mejoras `passive`, multiplicado por la
  reputación (`1 + rep × 0.002`) y por las reformas.
- **Fases** (por W acumulados): 0 Radio de bolsillo · 500 FM/Bluetooth · 5 000
  Altavoz portátil · 30 000 Monitor de estudio · 150 000 Torre de coche ·
  800 000 Subwoofer de competición · 4 M Equipo de directo · 20 M Line array de
  gira · 120 M Muro de estadio. Cada fase abre mejoras, tamaños de driver y
  puestos.

### 3.2 Mejoras (estantería, 14)
Dinamo reforzada, Brazo robótico, Estación SMD, Bobinas de calidad, Prensa de
conos, Fresadora CNC, Bobinadora automática, Línea de montaje, Cámara anecoica,
Fundición de imanes, Celda robotizada, Planta de montaje, Taller de gira,
Fábrica propia. Coste `baseCost × costMult^n` (×1.15 a ×1.21). Dos familias:
`click` (W por giro) y `passive` (W/s). La estantería enseña cuatro huecos y
cada hueco cambia de mejora según avanza la partida.

### 3.3 Reformas (4)
Pintar paredes (+5 %), limpiar estanterías (+5 %), reparar banco (+10 %), barrer
(+3 %). Compra única; el coste escala con la fase (`REFORM_PHASE_SCALE` = 2.0).
Visualmente quitan suciedad y desgaste del taller (`_wear`).

### 3.4 Puestos (`GameState.STATIONS`)
Cinco con trabajo temporizado (`start_job`, unidades de taller de
`WORK_UNIT_SEC` = 20 s): **mesa** (diseño), **desguace**, **proyectos**,
**línea** y **escucha**; más la dinamo y la estantería. Cada puesto sube de
nivel (`STATION_LEVEL_UP_COST`): desguace 600 / 3 000, proyectos 2 000 / 10 000,
mesa 3 000 / 15 000, escucha 45 000 / 220 000 W.

### 3.5 Herramientas (10, una por efecto)
| Puesto | Herramienta | Efecto |
|---|---|---|
| Desguace | Destornillador de carraca (150) | +1 pieza por lote |
| Desguace | Pistola de calor (250) | −20 % tiempo |
| Desguace | Imán de clasificar (600) | siempre el máximo del lote |
| Proyectos | Calibre (400) | −20 % coste W de proyectos de pieza |
| Proyectos | Bobinadora de mano (1 200) | −50 % tiempo de bobinas |
| Proyectos | Prensa de conos (1 200) | −50 % tiempo de conos |
| Mesa | Sierra de banco (8 000) | grosor de pared > 20 mm |
| Mesa | Fresadora (15 000) | contrachapado y fibra de carbono |
| Escucha | Micrófono de medida (5 000) | margen de medida ±15 % → ±4 % |
| Escucha | Cámara anecoica (40 000) | margen 0 % y +10 % reputación por modelo |

Comprar una la hace aparecer en el mundo: las seis de mano cuelgan del panel de
la pared; las cuatro grandes están junto a su puesto.

### 3.6 Materia prima, rarezas y desguace
- Cuatro familias de pieza: imanes, conos, bobinas, paneles (con tope y
  regeneración propios).
- Cinco rarezas con el mismo color en mundo y UI: Común, Buena, Fina, Prime,
  Reliquia.
- **Desguace**: el contenedor del patio acumula hasta 3 lotes (llega uno cada
  90 s); radio de cocina, equipo de coche, monitor de estudio, cabina de directo,
  según la fase.
- **Proyectos de pieza**: gastan W y tiempo de taller para subir de rareza.
- **Aparatos hallados (8)**: radio, cascos, tele de tubo, puerta de coche,
  mueble de salón, amplificador quemado, bafle de PA, equipo de cabina. Se
  restauran ranura a ranura con piezas; al completarse dan reputación (2 a 80) y
  piezas extra (1 a 6) según rareza, y desaparecen del escenario.

### 3.7 Diseño y fabricación de altavoces
Editor de la mesa de diseño. Entradas: litros, grosor de pared, tipo de caja
(sellada, bass-reflex, bandpass), material (cartón, MDF, contrachapado, fibra de
carbono), número y tamaño de drivers (2" a 24"). `compute_stats` devuelve SPL,
graves, eficiencia y pureza con acoplamiento driver/caja (volumen mínimo por
driver), interferencia entre drivers y compromiso graves/eficiencia/tamaño.
Construir consume piezas, da reputación y deja el modelo en la estantería de
exposición. La **línea de montaje** repite un modelo ya diseñado; la **cabina de
escucha** mide el modelo real (sin ella, las estadísticas se ven con margen).

### 3.8 Meta
- **Reputación**: sube con modelos y aparatos; multiplica W/s.
- **Logros (10)**, de "Primera chispa" a "Sonido de directo".
- **Guantera de la furgoneta**: 5 papeles del dueño anterior (solo texto).
- **Guardado** automático cada 5 s (`user://decibel_tycoon_save.json`) y
  progreso sin conexión.

## 4. Evolución del jugador

| Momento | Qué hace | Qué se abre |
|---|---|---|
| Fase 0 (0 W) | Girar la manivela, primeras mejoras, reformas baratas | estantería, dinamo |
| Fase 1 (500) | Desguazar radios, primeros altavoces de 4"–8" | banco de proyectos |
| Fase 2 (5 000) | Altavoz portátil, bobinas de calidad, driver 10" | herramientas de desguace/proyectos |
| Fase 3 (30 000) | Monitor de estudio, driver 12", fresadora CNC | cabina de escucha, sierra y fresadora |
| Fase 4–5 | Torre de coche, subwoofer; 15"–18"; línea y cámara anecoica | línea de montaje, cámara |
| Fase 6–8 | Directo, gira, estadio; 21"–24"; fábrica propia | economía de millones de W/s |

El taller debe **verse** esa evolución: sucio y casi vacío al principio
(ver `docs/PENDIENTE.md` A.6: hoy solo las herramientas empiezan ocultas; el resto
del taller está montado desde el inicio) y lleno y limpio al final.

## 5. El mundo

- **Sala** 8.4 × 9.6 × 3.1 m (`WorldData.ROOM`), **patio** 7 × 9 m detrás de
  la puerta con furgoneta, contenedor de desguace, bidones y poste.
- **Puestos** (cada uno es un nodo aislado en el árbol de escena): dinamo
  (banco, centro), estantería (pared oeste), mesa de diseño (pared este), banco
  de proyectos, cabina de escucha, línea de montaje (fondo), panel de
  herramientas (fondo), patio.
- **Aparatos hallados** repartidos por sala y patio.
- **Jugador**: primera persona, 1.55 m de ojos, manos y antebrazos con dedos
  articulados que cierran el puño al tocar, cuerpo invisible que proyecta
  sombra. Controles táctiles (joystick + mirar) y ratón/teclado.
- **Colisión**: huellas rectangulares por mueble (`WorldData.*_FOOT`),
  verificadas con `tools/check_footprints.gd`.

## 6. Dirección de arte y planos

**Estilo**: low-poly plano y saturado, sin texturas, de primitivas. Referencia:
POLYGON / Schedule 1 (contraste 1.12, saturación 1.25, renderer GL
Compatibility). Se permiten modelos CC0 (p. ej. Kenney) cuando encajan; hoy solo
la cinta y las cajas de la línea de montaje.

**Escala**: todo en metros reales. Las herramientas del juego van a **×2.2**
(`TOOL_WORLD_SCALE`) para que se lean en pantalla, todas por igual.

**Planos** (`scripts/blueprints.gd`): cada mueble se define en milímetros —
piezas, medidas, material, posición — y se construye con
`WorldBuilder._build_blueprint`. La hoja de planos se dibuja desde los mismos
datos, así plano y modelo no se desvían.

| Plano | Estado |
|---|---|
| `MESA_DISENO` (patas, travesaños, estante inferior, cajones con tiradores, cantos) | **hecho** |
| Banco de la dinamo | por convertir |
| Estantería de mejoras | por convertir |
| Banco de proyectos | por convertir |
| Cabina de escucha | por convertir |
| Línea de montaje | parcial (cinta Kenney) |
| Mueble de salón / aparatos hallados | construidos a mano, medidos |

**Herramientas de control de calidad**
- `tools/asset_lineup.gd` — hoja de modelos en fila: caja envolvente, regla en
  cm, medidas contra referencia real (`!` si se desvía > 35 %).
- `tools/check_footprints.gd` — huellas de colisión frente a las mallas.
- Captura de pantalla sin ventana: `xvfb-run … godot --rendering-driver opengl3
  --script <script>` (ver `ESTADO.md`).

## 7. Tecnología
Godot 4.3, GDScript, renderer GL Compatibility. Autoloads `GameState` (toda la
economía, sin referencias a render) e `InputState`. Mundo construido por código.
Exporta a Web, Android, Windows, Linux y macOS (`export_presets.cfg`).

## 8. Hoja de ruta
**Siguiente**: convertir el resto de muebles a planos; nitidez y enfoque (mejor
suavizado de bordes, más detalle por objeto); resalte al apuntar; partículas al
girar/comprar; sonido posicional; pausa; guardado visible.
**Con decisión previa del diseñador**: carga real de la furgoneta, cintas y
brazos robot con varios trabajos, reescritura a 8 familias de componentes, hueco
extra de cola por nivel de puesto.
**Deliberadamente fuera**: multijugador, monetización, combate.
