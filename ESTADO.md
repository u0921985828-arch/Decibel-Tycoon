# ESTADO

## Última sesión (auditoría y jugabilidad)

Hecho: economía ×30 en costes y +0.08 en crecimiento (final a ~17 h con 2 giros/s; antes 1,6 h) · guardado robusto (tipos validados, escritura atómica, copia `.bak`) · puestos de pago (hallazgos 600 W, escucha 1500 W, línea 12000 W; guardados antiguos los traen abiertos) · música sintetizada con volumen propio · fusión de mallas estáticas (draws −32 %) + MSAA 2x · aparatos y herramientas construidos desde planos (`scripts/blueprints_obj.gd`) · `docs/planos/` con despiece y vistas acotadas de todo el mundo · `tools/run_checks.sh` + GitHub Actions.

Reglas aprendidas:
- Cualquier script de herramienta que compare mallas debe fijar `Engine.set_meta("sin_fusion", true)` antes de cargar la escena (si no, las mallas estáticas salen fusionadas).
- `tools/run_checks.sh` debe dar 4 OK antes de subir cambios de economía, guardado o mundo.
- Los scripts de `--script` no pueden nombrar clases que usen autoloads (`GameState`) en tiempo de compilación: usar `Engine.set_meta` o cargar la escena.

Decisiones tomadas (antes pendientes):
- Furgoneta: se queda como está (lotes por temporizador + llegada visual); sin mecánica de ruta.
- Cinta/brazo y plaza de cola extra: resueltos con **serie automática** en la línea (reinicia el mismo trabajo hasta que falten piezas o W), sin cola múltiple.
- Estaciones y Sala/Patio: el código sigue siendo la fuente; `docs/planos/` se regenera con `tools/bake_blueprints.gd`. Convertirlas a planos-primero se descartó (riesgo alto, sin cambio visible). Mesa de diseño, aparatos y herramientas sí nacen de planos.
- Mano: sostiene 6 s la herramienta recién equipada (mismo modelo que la pared).
- Sigue sin hacer (diseño grande): componentes/rarezas/chatarra de `docs/DISENO_COMPONENTES.md`.

Colisiones (capa 4, `WorldBuilder._build_colliders`): suelo, techo, paredes con hueco de puerta, una caja orientada por cada malla sólida de cada mueble (la mesa es su tablero y patas, no un bloque) y una caja por aparato hallado. El jugador (`WorldData.clamp_player`) respeta huellas + aparatos (rectángulos orientados), nunca queda fuera de la sala/patio al salir de un mueble y, si queda atrapado entre obstáculos, va al punto libre más cercano. Brazos: se echan atrás los metros justos ante un sólido; los dedos se detienen al tocar sólidos o el mango; al agarrar un aparato la mano se posa sobre su superficie y el jugador se agacha si está bajo. `tools/check_collisions.gd` lo comprueba (también en run_checks).

Pendiente: probar rendimiento real en navegador/móvil · Android sin SDK (táctil probado con eventos sintéticos) · estaciones y Sala/Patio aún por código (planos solo documentan) · decisiones de diseño de abajo.

## Cierre de esta sesión (más reciente)

- Auditoría de los 11 scripts: arreglados timers duplicados en `ui.gd` (`_start_game_loop_timers`), rango de clic = `LOOK_RANGE`, `add_child` doble en la lista de modelos, guía duplicada en el HUD.
- Visual: dinamo, línea, banco de proyectos, 8 aparatos hallados, estantería, furgoneta (arcos/tapacubos) y bidones con más capas de detalle.
- Layout: `BENCH_Z=-2.4` (pasillo trasero 1,5 m) y huellas `PROJECTS_FOOT/LINEA_FOOT/BOOTH_FOOT` en `world_data.gd`.
- Exportación: presets Web/Android/Windows/Linux/macOS en `export_presets.cfg`, renderer `gl_compatibility`; Web/Linux/Windows/macOS exportados y probados aquí, Android sin probar (no hay SDK). Guía: `docs/EXPORTAR.md`.

## Tarea anterior: lista de pendientes para la siguiente sesión

Última sesión: arreglos de mundo (herramientas que faltaban, economía de
herramientas de pago, niveles de puesto, furgoneta), auditoría de colocación
completa, patio sobreexpuesto arreglado, y carrocería real en furgoneta +
cabina de escucha. Todo en `ccr-ebe58d9b-wr36m8`, pusheado, working tree limpio.

Detalle largo de todo lo ya hecho: `docs/PENDIENTE.md`. Este archivo es solo
la lista de lo que queda.

## Pendiente que es solo ejecutar (sin decisión de diseño)

- **A.1 resalte al apuntar**: ya hecho (`Label3D` con contorno en `main.gd`,
  `_highlight_label`). Nada que hacer.
- **A.3 pausa**: ya hecha (`_toggle_pause` en `ui.gd`, tecla P). Nada que hacer.
- **A.4 sonido con sitio**: ya hecho para dinamo/desguace/línea/escucha
  (`sfx.play_at`). Quedan como sonido global, y está bien así: `buy`,
  `reform`, `build` (al completar un modelo), `craft` (pieza general) y
  `error` — son eventos de menú/UI, no tienen un sitio físico claro en el
  taller.
- **A.5 guardado visible**: ya hecho (`✓ Guardado` en `ui.gd`).
- **A.6 primera partida**: hecho (herramientas y puestos de pago).
- **A.7 opciones**: fov, invertir eje, tamaño de interfaz y volumen general ya
  hechos. música hecha (`sfx.gd`, volumen propio).

## Pendiente que SÍ pide una decisión de diseño (no tocar sin que el usuario decida)

1. **Furgoneta con carga real** (`docs/PENDIENTE.md` sección B). Hoy es
   decorado + guantera narrativa + reacción visual de llegada. Falta decidir:
   ¿la furgoneta trae/lleva lotes de verdad (reemplazando el temporizador
   actual de desguace)? ¿hay mecánica de "ruta"? Esto cambia cómo se generan
   los lotes de desguace, no es solo arte.
2. **Cinta transportadora / brazo robótico** (`docs/DISENO_TALLER.md`, pasos
   3–6). Pide que un puesto pueda tener más de un trabajo en curso a la vez;
   hoy la arquitectura es un trabajo por puesto. Idea a validar con el
   usuario antes de tocar código: en vez de cola múltiple de verdad, que la
   herramienta simplemente "auto-reinicie" el mismo trabajo al terminar
   (reutilizando la arquitectura actual de un trabajo por puesto) — más
   barato, pero no es lo mismo que lo descrito en el documento de diseño.
3. **Componentes, rarezas y chatarra** (`docs/DISENO_COMPONENTES.md`, 8
   familias). Reescritura grande del sistema de componentes/chatarra; no
   empezada. Pide una sesión de diseño propia, no un parche sobre la marcha.
4. **Plaza de cola extra por nivel de puesto** (`docs/DISENO_TALLER.md` §5).
   Los niveles de puesto ya existen (+1 ranura de herramienta por nivel),
   pero la "plaza de cola" que el documento también describe para
   desguace/proyectos necesita la misma arquitectura multi-trabajo que el
   punto 2 — depende de esa misma decisión.

## Dónde mirar

- `docs/PENDIENTE.md`: historial detallado, con lo ya cerrado explicado.
- `docs/DISENO_TALLER.md`, `docs/DISENO_COMPONENTES.md`: diseño de lo que
  falta por implementar (puntos 2–4 de arriba).
- `scripts/world_builder.gd`: toda la geometría 3D del mundo.
- `scripts/game_state.gd`: economía, guardado, niveles de puesto.

---

## Tarea en curso: plan del estudio de juego (LARGA)
Origen: `estudio_juego.md` (scratchpad). Ataque a todo, en orden de riesgo bajo → alto.

### Criterios verificables
- C1: parse headless sin errores ni warnings de mesh vacío.
- C2: reforma compra cambia W/s o rep (test headless con valores antes → después).
- C3: click escala con la fase (test headless).
- C4: hay audio: `AudioStreamPlayer` en escena al tocar dinamo/comprar (test de nodo creado + captura de que no falla).
- C5: guía de 3 pasos avanza por eventos reales (test headless del estado).
- C6: último altavoz construido aparece como modelo 3D en el taller (captura Xvfb).
- C7: logros se desbloquean una vez y se guardan (test serialize/deserialize).
- C8: menú de pausa abre/cierra, aplica sensibilidad y reinicia (test headless).
- C9: footprints de suelo generados desde la misma tabla que los objetos (test de colisión existente sigue pasando).

### Caso reservado
Partida guardada antigua (sin claves nuevas) carga sin error y con valores por defecto.

### Plan (pesos en minutos)
1. [10] Warnings headless de mesh vacío: localizar y corregir.
2. [15] Reformas con efecto real (+% rep o +% W/s) y coste escalado por fase. C2.
3. [10] Click escala con la fase. C3.
4. [25] Audio procedural (generator en código) para click, crank, compra, fabricación, reforma. C4.
5. [20] Guía de 3 pasos (dinamo → 1ª mejora → 1er altavoz) en la UI. C5.
6. [35] Representación 3D del último altavoz en el taller. C6.
7. [20] Logros básicos (8) con toast y guardado. C7.
8. [20] Menú de pausa: sensibilidad, volumen, reinicio. C8.
9. [30] Footprints generados desde la data de objetos. C9.
10. [10] Cierre: revisión de diff, caso reservado, ESTADO final, commit + push.

Total estimado: ~195 min. Cadena de riesgo en 4 (audio): generator → fallback a silencio si no hay dispositivo.

### Progreso: 100 % de los pasos (ver commits)
1. Warnings de mesh vacío: NO eran bugs. Son del driver dummy de headless (aparecen también con un BoxMesh suelto). En ejecución con ventana no salen. Hecho: documentado aquí, sin cambios de código.
2. Reformas: bonus real de W/s (+5/+5/+10/+3 %) y coste × (1 + 2·fase). Commit 3d6dab5. C2 ✔ (test_reform2).
3. Dinamo: `click_gain()` = click × (1 + 0.5·fase). Commit 29e371d. C3 ✔.
4. Audio: `scripts/sfx.gd` sintetiza 7 sonidos en código (AudioStreamWAV). Commit 3319a5a. C4 ✔ (test_sfx); sin dispositivo de audio cae al dummy.
5. Guía 3 pasos: `guide_step` en GameState, etiqueta en HUD, partidas antiguas con progreso se marcan como terminadas. Commit 2bd1ac4. C5 ✔ (test_guide).
6. Expositor 3D del altavoz: YA EXISTÍA (`_add_model_prop` en la mesa de diseño). Se corrigió el límite de 10: se retira el más antiguo. Commit 8401bc7. C6 ✔ por código; captura pendiente de sheet.
7. Logros (8): `ACHIEVEMENTS_DEF`, aviso con toast, guardado; carga silenciosa. Commit ece4cb4. C7 ✔ (test_ach).
8. Menú "Menú" en HUD: sensibilidad, volumen de efectos (fichero de ajustes aparte), logros, reinicio con doble toque. Commit b3c998a. C8 ✔ en lógica (test_settings); la hoja no se ha capturado.
9. Huellas: `tools/check_footprints.gd` compara cada huella con la malla real. Furgoneta ajustada (z 6.50..7.36). Commit 31f87ee + 9109df0. C9 ✔ (bad=0; la furgoneta se comprueba a mano por ser dos mallas).

### Caminos cerrados
- Suprimir los warnings de mesh vacío: no son nuestros, son del driver dummy.
- Comparar huella contra la unión de mallas cercanas: los muebles vecinos contaminan la unión; se usa la malla individual más cercana.

### Decisiones
- Cada paso = commit propio, pusheado a ccr-ebe58d9b-wr36m8.
- Ajustes del usuario en `user://decibel_tycoon_settings.cfg`, separados de la partida.

## Tarea anterior (cerrada): icons 3D
Respuesta a "todo" tras el bloqueo de puntos amarillos/UHD+Schedule I/
electrónica real: marcadores rediseñados, física de altavoces real en
compute_stats, mejora visual (sombras/glow) dentro de la arquitectura
actual, y mecánica de reputación (antes muerta) como "crecimiento de
negocio" — ver commits ceaff5b y e5839ee.

## Tarea anterior (cerrada)
Avatar de jugador visible (primera persona), estilo low-poly procedural
consistente con el resto del juego. Personaje: técnico electrónico
rasta, elegante, "del ghetto pero elegante" (cadena de oro, gorro/tam
con rastas asomando, chaqueta abierta, pantalón ancho, zapatillas).

## Criterio verificable
Captura Xvfb/OpenGL mirando hacia abajo desde el spawn muestra torso,
brazos, cadena y piernas del cuerpo sin errores de parseo headless.

## Caso reservado
Tocar la dinamo (click_station) sigue funcionando igual tras añadir el
cuerpo (el raycast de interacción no debe quedar bloqueado por la
nueva geometría del propio jugador).

## Plan (pesos en minutos)
1. [10] Función `_build_player_body()` en world_builder.gd: gorro+rastas,
   cadena, torso/chaqueta, brazos, piernas, zapatillas.
2. [5] Enganchar al nodo Player (hijo directo, no de Head, para que
   gire con el yaw pero no con el pitch).
3. [2] Parse-check headless.
4. [5] Captura visual mirando hacia abajo.
5. [5] Corregir lo que se vea mal.
6. [3] Verificar que tocar la dinamo sigue abriendo/funcionando.
7. [3] Commit + push.

Estimado total: ~30 min.

## Hecho
1-7 completos. `_build_player_body()` añadida y enganchada a Player;
parse-check headless limpio; verificado visualmente en PITCH_MIN real
(reachable in-game); 2 bugs encontrados y corregidos (gorro/rastas
invadían el frustum propio → layers=1<<19 + Camera3D.cull_mask=524287;
cadena en Z positivo, detrás del torso → movida a Z negativo, delante).
Commit c9388f6, pusheado a ccr-ebe58d9b-wr36m8.

## Caminos cerrados
- Ocultar accesorios de cabeza por posición ("detrás" de la cámara a
  pocos cm) → no funciona, el frustum de 62° los sigue cubriendo.
  Cambiado a capas visuales (robusto, independiente de la posición).

## Decisiones
- Body geometry: primitivas (caja/cilindro/cono/toro), coherente con
  el resto del juego — no assets externos, no rig/animación compleja.
- Cuerpo colgado del nodo Player (sigue yaw), no de Head (no sigue
  pitch) — convención estándar de "cuerpo en primera persona".

## Hecho (batch "mejorar x20", confirmado opción A)
- Marcadores de suelo → anillo sutil (ceaff5b)
- compute_stats físico real, Hoffman, interferencia (ceaff5b)
- Sombras + glow en WorldEnvironment (ceaff5b)
- rep: mecánica de reputación/crecimiento de negocio (e5839ee)
- Colisión sólida banco/estantería/mesa (47c577c)
- Hover-texts más ricos (hint, dinamo, mesa, mejoras) + hardware de
  detalle (tornillos, escuadras, cable dinamo-multímetro) (d6a13ba)

## Pendiente (no bloqueante, dentro de "x20")
- Variedad visual en piezas/tiles construidos (los modelos fabricados
  no tienen representación 3D propia en el taller, solo en el HUD)
- "Modos de colocación": este juego no tiene un sistema de colocación
  libre por el jugador (todo es fijo, generado una vez al cargar) — no
  hay nada que mejorar ahí salvo que se pida construir ese sistema
  desde cero, que sería una función nueva, no una mejora

- Colisiones v2: sólidos también para detalles de pared/patio (≥2 cm, no colgados de nodos dinámicos; 210 piezas); mano izquierda limita dedos como la derecha; dedos probados con 4 puntos por falange (radio 8,5 mm); palma se posa a 1,2 cm del aparato.

- Personaje (scripts/character.gd): proporciones humanas (altura 1,67 m, cabeza 0,22, muslo 0,405, pierna 0,395, brazo 0,286, antebrazo 0,248), tronco/miembros por secciones elípticas (`_loft`), esqueleto caderas→columna→cuello→cabeza, IK de dos huesos en piernas (pie plano) y brazos; anima andar, sentadilla con tronco inclinado y alcanzar con la mano derecha. Cabeza/brazos/manos en capa 20 (solo tercera persona, tecla V); en primera persona se ve tronco y zapatillas al mirar abajo (PITCH_MIN −1.3).
- Agarre de aparato (`Player.grasp_appliance`, tabla GRASP): borde superior lejano, el jugador da el paso que falta (`_approach`), se agacha y la mirada baja hacia el objeto (`_look_p`). Capturas: tools/shot_grasp.gd, tools/shot_character.gd.
- Disco 0,2×0,07×0,2 del frente de la cabina = pirámide de espuma acústica (`_cone`), no es un fallo.
- Personaje v2: sentadilla con tronco menos inclinado (0,62 rad) y torso 7 cm atrás (sin esquina verde en 1a persona), dedos articulados (3 falanges + pulgar) del cuerpo con la pose GRASP al alcanzar.
- APK Android debug: SDK en /opt/android-sdk (cmdline-tools, build-tools 34, platform 34), editor_settings export/android/android_sdk_path; godot --headless --export-debug Android build/android/DeciBelTycoon.apk (25 MB, arm64, firmado con debug.keystore).
