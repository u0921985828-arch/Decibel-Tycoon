# Estado del proyecto — para la siguiente sesión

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
- **A.6 primera partida**: hecho para las herramientas (coste + oculta hasta
  comprar). **Queda**: la estación de escucha, la línea de montaje y los
  aparatos hallados siguen montados y usables desde el minuto 1, sin coste.
  Mismo patrón que ya existe para herramientas (`tools_bought` +
  `_tool_prop_nodes`), solo falta aplicarlo a esas tres cosas.
- **A.7 opciones**: fov, invertir eje, tamaño de interfaz y volumen general ya
  hechos. **Queda**: no hay sistema de música (solo `sfx.gd` de efectos), así
  que un volumen de música aparte no tiene nada que controlar todavía — esto
  no es un bug, es que falta decidir si el juego quiere música de fondo.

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
