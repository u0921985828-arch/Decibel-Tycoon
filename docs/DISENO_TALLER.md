# Puestos, herramientas y amueblado del taller

Diseño, todavía no implementado. Va con `docs/DISENO_COMPONENTES.md`: aquel dice
qué se recoge, este dice dónde se trabaja y con qué.

## Lo que hay hoy

Una sala de 8.4 × 9.6 × 3.1 m (`WorldData.ROOM`) y un patio de 7 × 9 detrás de
la puerta. Dentro, tres muebles con huella sólida (`BENCH_FOOT`, `SHELF_FOOT`,
`TABLE_FOOT`) y cuatro placas de reforma:

| Mueble | Dónde | Qué hace |
|---|---|---|
| Banco con dinamo | centro, z = −3 | clic → W (`click_station`) |
| Estantería | pared izquierda | cuatro huecos de mejora (`upgrade`) |
| Mesa de diseño | pared derecha | editor de caja (`editor_station`) |
| 4 placas de reforma | paredes | compra única, +% W/s |

El patio está vacío y la mitad trasera de la sala también. Todo el juego cabe
en tres puntos, así que moverse no decide nada.

## 1. Principio

**Un puesto, una decisión.** Un mueble que solo abre una hoja no merece sitio;
si abre una hoja, que lo que se decida allí dependa de lo que haya *en* ese
puesto: sus herramientas, su cola, su inventario.

Y **el espacio es un recurso**: la sala tiene huecos contados, así que montar
un puesto nuevo compite con otro. Es la decisión de taller que hoy no existe.

## 2. Puestos

Siete, de los cuales tres ya están. Cada uno tiene nivel (0 = no montado) y una
huella que ocupa.

| Puesto | Estado | Para qué | Desde fase |
|---|---|---|---|
| Dinamo | hay | W a mano; el suelo de la economía | 0 |
| Estantería de mejoras | hay | comprar mejoras | 0 |
| Mesa de diseño | hay | diseñar y construir el modelo | 0 |
| **Contenedor de desguace** | nuevo, patio | recoger lotes y desmontarlos | 0 |
| **Banco de proyectos** | nuevo | subir componentes de rareza, con cola | 1 |
| **Cabina de escucha** | nuevo | medir un modelo antes de venderlo | 3 |
| **Línea de montaje** | nuevo | construir en serie un modelo ya diseñado | 5 |

**Contenedor de desguace** (patio, junto a la puerta): acumula hasta 3 lotes.
Interactuar abre la hoja del lote con lo que trae; desmontar tarda y ocupa el
puesto. Está fuera a propósito: obliga a cruzar la sala y da uso al patio.

**Banco de proyectos** (pared del fondo, hoy vacía): una cola de hasta N
proyectos de pieza (N = nivel del puesto). Es donde se gasta el tiempo de
taller, no el W.

**Cabina de escucha** (esquina del fondo): mide un modelo construido y da sus
cuatro estadísticas *reales*. Sin ella, la mesa de diseño enseña las
estadísticas con un margen de error de ±15 %, que se estrecha con el nivel de
la cabina. Esto convierte `compute_stats()` en información que se compra, no en
un dato gratis.

**Línea de montaje** (mitad trasera de la sala): repite un modelo ya diseñado
sin pasar por la mesa. Consume componentes y tiempo, no decisión. Es lo que
hace que diseñar bien una vez compense diez veces.

## 3. Herramientas

Una herramienta no es una mejora: va **en un puesto**, se puede mover de puesto
y cambia lo que ese puesto puede hacer. Cada puesto tiene ranuras (1 al montarlo,
hasta 3 por nivel).

| Herramienta | Puesto | Efecto | Desde fase |
|---|---|---|---|
| Destornillador de carraca | desguace | +1 componente por lote | 0 |
| Pistola de calor | desguace | los `borde` sobreviven al desmontaje (si no, se rompen) | 1 |
| Imán de clasificar | desguace | ve la rareza del lote antes de desmontarlo | 2 |
| Calibre | proyectos | −1 componente de coste en cada proyecto | 1 |
| Bobinadora de mano | proyectos | proyectos de `bobina` a mitad de tiempo | 2 |
| Prensa de conos | proyectos | proyectos de `cono` a mitad de tiempo | 3 |
| Sierra de banco | mesa | desbloquea grosores > 20 mm | 2 |
| Fresadora | mesa | desbloquea `contrachapado` y `carbono` | 3 |
| Micrófono de medida | cabina | error de medida de ±15 % a ±4 % | 3 |
| Cámara anecoica | cabina | error a 0 %, y +10 % de reputación por venta | 5 |
| Cinta transportadora | línea | +1 modelo en serie a la vez | 5 |
| Brazo robótico | línea | serie sin intervención mientras haya componentes | 6 |

Las herramientas se **encuentran y se reparan**, no se compran: salen de lotes
de desguace rotas (`Rota`), y repararlas es un proyecto de pieza como el de los
componentes. Así el desguace alimenta las dos ramas.

Diez de estas herramientas ya tienen icono dibujado o casi: `wrench`, `ruler`,
`magnet`, `coil`, `cone`, `panel` en `scripts/icons.gd`.

## 4. Amueblado: qué va en cada metro

La sala se reparte en nueve huecos de mueble (3 × 3 sobre la planta), con los
tres de hoy fijos y seis libres:

```
        pared del fondo (z = -4.8)
   [ proyectos ][  dinamo  ][  cabina  ]
   [ estantería][  libre   ][   mesa   ]     ← muebles de hoy en su sitio
   [  línea    ][  libre   ][  línea   ]
        puerta (z = +4.8) → patio: contenedor
```

- Los dos huecos **libres** del centro son para mobiliario de ambiente, que no
  da nada pero marca la fase: cajas apiladas, un ventilador, una radio que
  suena, los modelos fabricados expuestos (ya existe `_add_model_prop`).
- La **línea de montaje** ocupa dos huecos: es el único puesto que cuesta
  espacio de verdad, y por eso llega tarde.
- Las cuatro **placas de reforma** de hoy pasan a ser el estado visual del
  taller, no una compra suelta: al montar un puesto, su rincón se limpia.

## 5. Niveles de puesto

**Hecho en parte**: `GameState.station_levels` / `station_level_cost()` /
`level_up_station()`, botón "Subir de nivel" en la hoja de Herramientas.
Cada nivel da **+1 ranura de herramienta** para desguace, proyectos, mesa
(coste propio, no está en la tabla de abajo) y cabina — y de paso estrecha
el margen de medida de la cabina, que ya leía `station_level("escucha")`.
Sin tabla de coste todavía: línea (sin herramientas que poner en la ranura
de más, no tendría efecto). Lo que falta de este apartado: la plaza de cola
extra en desguace/proyectos — pide que un puesto lleve más de un trabajo a
la vez, el mismo cambio de arquitectura que piden `cinta_transportadora`/
`brazo_robotico` más abajo, y no se toca sin acotar eso primero.

Coste de montar y subir, en W, con la escala por fase de `craft_cost_for()`:

| | Montar | Nivel 2 | Nivel 3 |
|---|---|---|---|
| Desguace | 120 | 600 | 3 000 |
| Proyectos | 400 | 2 000 | 10 000 |
| Cabina | 9 000 | 45 000 | 220 000 |
| Línea | 150 000 | 750 000 | 3 500 000 |

Encajan entre los escalones de `UPGRADES_DEF` (12 → 3 200 → 60 000 →
11 000 000), así que compiten con las mejoras en vez de ir por otro carril.

## 6. Tiempo de taller

Lo que hoy no existe y lo sostiene todo: desmontar un lote, un proyecto de pieza
y una serie **tardan**. Sin tiempo, todo lo anterior es un clic con pasos de
más.

- Una unidad de tiempo de taller = 20 s reales, y baja con las herramientas.
- Mientras un puesto trabaja, su mueble se anima y no acepta otra orden.
- Fuera del juego cuenta igual, con el tope que ya tiene `MAX_OFFLINE_SEC`
  (12 h): al volver, los puestos han terminado lo que tenían en cola.

## 7. Orden de implementación

1. ~~Tiempo de taller y cola~~ — **hecho**: `WORK_UNIT_SEC`, `STATIONS`,
   `jobs` y `start_job` / `cancel_job` / `tick_jobs` / `job_progress` en
   `game_state.gd`, avisos de puesto ocupado en el HUD, y los trabajos
   guardados en segundos que siguen contando fuera del juego. Falta el primer
   tipo de trabajo real, que entra con el desguace.
2. ~~Contenedor de desguace y lotes~~ — **hecho** en lo que da el estado de
   hoy: `SALVAGE_LOTS`, un lote cada 90 s hasta 3, `start_salvage()` y el
   trabajo `salvage` que reparte piezas al terminar; contenedor en el patio
   con su rótulo y su huella. Falta que dé componentes con rareza, que llega
   con `docs/DISENO_COMPONENTES.md`.
3. Banco de proyectos → cierra el círculo de rarezas.
   2 bis. Planos y aparatos hallados, fijos en el escenario (ver
   `DISENO_COMPONENTES.md`, apartado 4 ter) — es barato de montar (son props
   con un Interactable encima) y da la primera razón para recorrer el taller
   entero, no solo los tres puestos de siempre.
4. Ranuras de herramienta en los puestos de hoy (mesa y desguace).
5. Cabina de escucha → hace que medir valga W.
6. Línea de montaje → cierra el juego largo.

## 8. Lo que deliberadamente no lleva

- **Empleados.** Convierten el taller en una hoja de cálculo y sacan al jugador
  del banco.
- **Mover muebles libremente.** Nueve huecos decide igual y no pide una
  interfaz de construcción.
- **Herramientas que se gastan.** Mantener no es diseñar; ver
  `docs/DISENO_COMPONENTES.md`, apartado 9.
