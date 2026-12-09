# ESTADO

## Tarea en curso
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
