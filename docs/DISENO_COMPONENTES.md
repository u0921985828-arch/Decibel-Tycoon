# Componentes, rarezas y de dónde salen

Diseño, todavía no implementado. Lo que hay hoy en `scripts/game_state.gd` son
cuatro piezas planas (`PIECE_TYPES`: conos, imanes, bobinas, paneles) que se
compran con W (`craft_piece`, lotes de 4) y se regeneran solas hasta un tope
(16/16/16/10). No hay rarezas, ni reutilización, ni nada que recoger: esperar
siempre basta. Esto lo sustituye.

## La idea en una línea

Los altavoces viejos son la materia prima. El taller no fabrica componentes de
la nada: los **saca de aparatos desguazados**, los clasifica por calidad y los
**sube de rareza** combinándolos. Comprarlos al proveedor sigue siendo posible,
pero solo en la rareza más baja y pagando.

## 1. Familias de componente

Ocho familias. Las cuatro primeras son las de hoy, renombradas; las otras
cuatro son nuevas y entran en las recetas a partir de ciertas fases.

| Familia | Qué es | Entra desde | Estadística que mejora |
|---|---|---|---|
| `cono` | Diafragma | fase 0 | pureza y SPL |
| `iman` | Motor magnético | fase 0 | SPL y eficiencia |
| `bobina` | Bobina móvil | fase 0 | eficiencia y pureza |
| `panel` | Madera del recinto | fase 0 | pureza (rigidez) |
| `arana` | Centrador | fase 1 | graves (control) |
| `borde` | Suspensión exterior | fase 1 | graves (excursión) |
| `terminal` | Bornes y cableado | fase 2 | eficiencia (pérdidas) |
| `filtro` | Cruce: condensador y bobina | fase 3 | pureza |

Las cuatro nuevas no rompen las partidas guardadas: lo que no está en el
guardado entra a 0 y las recetas de fase baja no las piden.

## 2. Rarezas

Cinco, iguales para todas las familias. La rareza no es decorativa: multiplica
el precio y suma calidad a la estadística de su familia.

| Rareza | Color | ×precio | +calidad | De dónde sale |
|---|---|---|---|---|
| Común | `TEXT_MUTED` | 1 | 0 % | Proveedor, regeneración, cualquier lote |
| Buena | `GOOD` | 2.5 | +8 % | Lotes de desguace, desmontar modelos propios |
| Fina | `REP` | 6 | +18 % | Lotes de fase ≥ 3, desmontar modelos de material alto |
| Prime | `WATTS` | 15 | +32 % | Lotes de fase ≥ 5, proyectos de pieza |
| Reliquia | magenta nuevo | 40 | +50 % | Hallazgo raro en lote (fase ≥ 7) y solo por proyecto |

La calidad de un modelo es la media ponderada de la rareza de lo que lleva, y
entra en `compute_stats()` como un factor sobre la estadística de cada familia,
nunca como un bonus plano: un imán Prime en una caja de cartón sigue sonando a
caja de cartón.

## 3. Precio base por familia

En W, rareza Común, fase 0. El precio real es
`base × ×precio_rareza × (1 + 0.6 × fase)`, la misma escala por fase que ya usa
`craft_cost_for()`, para que el ritmo no cambie.

| Familia | Base | Común f0 | Prime f0 | Común f5 | Prime f5 |
|---|---|---|---|---|---|
| `cono` | 4 | 4 | 60 | 16 | 240 |
| `iman` | 5 | 5 | 75 | 20 | 300 |
| `bobina` | 4 | 4 | 60 | 16 | 240 |
| `panel` | 3 | 3 | 45 | 12 | 180 |
| `arana` | 3 | 3 | 45 | 12 | 180 |
| `borde` | 3 | 3 | 45 | 12 | 180 |
| `terminal` | 2 | 2 | 30 | 8 | 120 |
| `filtro` | 6 | 6 | 90 | 24 | 360 |

El proveedor solo vende Común. Lo demás se consigue o se fabrica: de ahí que
una Prime "valga" 60 W pero no se pueda comprar por 60 W.

## 4. De dónde se recogen

Cuatro vías, de menos a más interesante.

**4.1 Proveedor (lo de hoy).** Botón de la tarjeta de pieza. Lotes de 4,
siempre Común, siempre disponible. Es el suelo, no la fuente principal.

**4.2 Regeneración.** Como hoy (`tick_passive`), solo Común y solo hasta el
tope. Deja de ser la vía óptima en cuanto hay recetas que piden rareza.

**4.3 Lotes de desguace.** La novedad. Aparece un **contenedor** en el patio
(interactuable nuevo, `interact_type = "salvage"`). Cada cierto tiempo llega un
lote: un aparato viejo que se desmonta. Lo que da depende de la fase, no del
azar puro.

| Lote | Desde fase | Da | Rareza |
|---|---|---|---|
| Radio de cocina | 0 | 2–4 componentes | Común, 15 % Buena |
| Equipo de coche | 2 | 4–7 | Buena, 20 % Fina |
| Monitor de estudio | 4 | 6–10 | Fina, 15 % Prime |
| Cabina de directo | 6 | 10–16 | Fina/Prime, 3 % Reliquia |

Un lote cada 90 s reales, acumulables hasta 3 sin recogerlos, para que volver
al taller tenga sentido sin castigar al que se va. Desmontarlo cuesta tiempo de
taller, no W.

**4.4 Desmontar lo propio.** Un modelo fabricado se puede deshacer en la mesa.
Devuelve el **60 %** de sus componentes, conservando la rareza, pero pierde los
`panel` (la madera va cortada). A cambio se pierde el W/s que daba y la
reputación no se devuelve. Es la válvula de escape para un diseño fallido y la
razón de que un modelo malo no sea dinero tirado.

## 4 bis. La chatarra: qué hay dentro de un lote

Un lote no trae componentes sueltos: trae **trastos**. El desguace los
despieza, y de ahí salen los componentes. Así el lote es una decisión (qué
despiezo primero, con el puesto ocupado) y no un saco de recursos.

Ocho trastos. `Despiece` es lo que da entero y en buen estado.

| Trasto | Lotes donde sale | Despiece |
|---|---|---|
| Radio de cocina | radio, coche | 1 `cono`, 1 `iman`, 1 `bobina` |
| Cascos rotos | radio, coche | 2 `bobina`, 1 `iman` |
| Tele de tubo | radio, coche, monitor | 2 `iman`, 1 `panel`, 1 `terminal` |
| Mueble de salón | radio, coche | 3 `panel` |
| Puerta de coche | coche, monitor | 2 `cono`, 2 `borde`, 1 `arana` |
| Amplificador quemado | coche, monitor, cabina | 2 `terminal`, 1 `filtro`, 1 `panel` |
| Bafle de PA reventado | monitor, cabina | 2 `cono`, 2 `iman`, 1 `filtro`, 1 `borde` |
| Caja de herramientas | todos, 8 % | 1 **herramienta rota** (ver `DISENO_TALLER.md`) |

Un lote trae de 2 a 6 trastos según su categoría (radio 2, coche 3, monitor 4,
cabina 6), sorteados entre los que esa categoría admite. Cuatro trastos
despiezados dan del orden de 8–12 componentes: el mismo orden de magnitud que
las cantidades de la tabla del apartado 4.3, que se calculaba a ojo y ahora sale
de aquí.

### El estado: la estadística que lo junta todo

Cada trasto llega con un **estado de 0 a 100**, sorteado al aparecer el lote y
visible antes de despiezar solo si el puesto tiene el imán de clasificar.

De ese número salen las dos cosas que importan, y por eso no hace falta ninguna
otra tirada:

- **Cuánto se recupera**: `ceil(unidades_del_despiece × estado / 100)`, mínimo 1
  componente. Un bafle hecho polvo da 2 de 6; uno sano, los 6.
- **Con qué rareza**: estado < 40 Común · 40–69 Buena · 70–89 Fina · 90+ Prime.
  Reliquia no sale nunca del estado: solo del 3 % de la cabina de directo.

El estado se sortea entre `min` y 100, donde `min` lo pone la categoría del
lote: radio 10, coche 25, monitor 45, cabina 60. Es lo que hace que subir de
fase mejore la materia prima sin tocar ninguna otra cifra, y lo que da sentido
a elegir **qué** se despieza cuando el puesto solo puede con uno a la vez.

Las herramientas desplazan el estado, no lo sustituyen: la pistola de calor
suma 15 al estado de los `borde` y el destornillador de carraca suma 10 a todo
el trasto. Un tope de 100 cierra la escala.

## 4 ter. Hallazgos: planos y aparatos para restaurar

Lo de arriba (lotes, trastos) es el flujo que se repite solo, cada 90 s. Esto
es lo contrario: cosas **fijas, una por partida**, puestas a mano en el
escenario, que premian explorar el taller en vez de solo esperar en él. Añade
la capa de "a ver qué hay por aquí" que un incremental necesita para no ser
solo una cola de contadores.

### Planos

Un plano es un papel en el escenario (banco, estantería, mesa, patio, la
pared del fondo que hoy está vacía) que al recogerse desbloquea algo **antes**
de lo que tocaría por fase: un material, un tipo de caja, o un diseño de
modelo con sus cifras ya fijadas (un "modelo de catálogo" que se puede
fabricar sin pasar por el editor).

8 a 10 planos por partida, repartidos en dificultad:

| Dificultad | Dónde | Ejemplo de desbloqueo |
|---|---|---|
| Fácil (a la vista, fase 0-1) | sobre el banco, en la estantería | Bandpass, dos fases antes |
| Media (detrás de un mueble, fase 2-3) | detrás de la mesa, bajo el banco | Contrachapado, una fase antes |
| Difícil (hay que rodear o agacharse, fase 4+) | rincones del patio, bajo la furgoneta | Fibra de carbono, un modelo de catálogo de alta gama |

Un plano no se compra ni se repite: si se pasa por alto, se queda ahí para
cuando se vuelva a mirar. No caduca y no tiene coste quitarlo.

### Aparatos hallados

Un aparato hallado es distinto de un trasto de lote: está **fijo en el
escenario**, roto a la vista, y lleva pintada su propia rareza (el color de
la tabla del apartado 2: borde verde Común, azul Buena, violeta Fina, ámbar
Prime, magenta Reliquia). Es el objeto que da el nombre a la mecánica que
pedías: "me encuentro una radio verde" o "me encuentro una legendaria".

Reglas:

- El aparato tiene **N ranuras**, una por familia que le falta (una radio
  pequeña: `cono` + `iman`; un equipo grande: las ocho familias).
- La rareza del aparato es un **techo**, no un suelo: en una radio Común solo
  entran componentes Común (nada mejor, y no hace falta nada peor). En una
  Reliquia entra desde Común hasta Reliquia, pero la recompensa depende de
  con qué la llenes.
- Al completar todas las ranuras, el aparato se repara: suelta un componente
  de la **misma rareza que él** en una familia a elegir, más reputación fija,
  y desaparece del escenario (no vuelve a aparecer).
- Reparar uno Común es casi gratis y enseña la mecánica; reparar uno
  Reliquia pide haber acumulado componentes Prime de sobra para meter en las
  ranuras, así que llega tarde por sí solo, sin necesidad de ponerle fase
  mínima.

Reparto por partida: 2 Común (fase 0, a la vista), 2 Buena (fase 1-2), 2 Fina
(fase 3-4), 1 Prime (fase 5+), 1 Reliquia (fase 7+, el más escondido de
todos). Son 8 aparatos fijos, visibles desde el principio como siluetas
rotas aunque no se puedan llenar todavía: se ve lo que falta por hacer.

### Por qué esto y no una tirada

Ni el plano ni el aparato dependen del azar: están puestos una vez y se
descubren explorando. El azar ya vive en el estado de cada trasto (apartado
4 bis); aquí lo que varía es dónde mira el jugador, no un número. Las dos
mecánicas se alimentan entre sí: los aparatos piden componentes que solo dan
los lotes, y los planos adelantan los materiales que luego hacen falta para
que una ranura de aparato alto tenga sentido.

## 5. Proyectos de pieza: subir de rareza

Lo que cierra el círculo. En el banco de trabajo, un **proyecto** convierte
componentes bajos en uno alto de la misma familia:

```
4 Común  + 1 panel Común   → 1 Buena
3 Buena  + 1 terminal Buena → 1 Fina
3 Fina   + 1 filtro Fina    → 1 Prime
5 Prime  + 1 Reliquia        → 1 Reliquia      (solo fase ≥ 7)
```

Reglas: la proporción empeora al subir (de 4:1 a 3:1 y luego a 5:1 porque el
escalón Prime→Reliquia pide ya una Reliquia de semilla); cada proyecto cuesta
además W igual al precio de lo que produce; y ocupa tiempo de taller, así que
no se puede encadenar en un clic. Reliquia **no se compra nunca**: o sale de un
lote de fase 6, o no sale.

## 6. Qué piden las recetas

`build_cost_for()` pasa de pedir cantidades a pedir **cantidad + rareza
mínima**, en función del diseño:

- Cantidad: como hoy, por número de drivers y litros.
- Rareza mínima por tamaño de driver: 2"–8" Común, 10"–15" Buena, 18"–21" Fina,
  24" Prime. Un driver grande con componentes de radio de cocina no se
  construye, no es que salga malo.
- `arana` y `borde`: uno por driver desde la fase 1.
- `terminal`: uno por modelo desde la fase 2.
- `filtro`: uno por driver a partir del segundo, desde la fase 3 (un solo
  driver no cruza nada).

Y al revés: se puede construir con rareza **por encima** de la mínima, y ahí es
donde entra la decisión. Mismo diseño, tres precios y tres calidades.

## 7. Dónde toca el código

| Qué | Dónde |
|---|---|
| Familias y rarezas | `PIECE_TYPES` → `COMPONENT_DEF` + `RARITY_DEF` en `game_state.gd` |
| Inventario | `pieces: Dictionary` → `{familia: {rareza: cantidad}}`, y `serialize()`/`deserialize()` con migración del formato viejo |
| Precio | `craft_cost_for()` pasa a `component_cost(familia, rareza)` |
| Receta | `build_cost_for()` y `can_build()` devuelven cantidad y rareza mínima |
| Calidad | `compute_stats()` recibe la rareza media por familia |
| Lotes | interactuable `salvage` nuevo en `world_builder.gd`, contenedor en el patio |
| Desmontar | `dismantle_model(i)` nuevo, al lado de `build_model()` |
| Proyectos | `start_project(familia, rareza)` con tiempo de taller |

## 8. Lo que esto rompe en la interfaz

La hoja de mejoras enseña hoy cuatro tarjetas de pieza en una fila. Ocho
familias × cinco rarezas no caben así: hace falta una **página de inventario**
con una fila por familia y una columna por rareza (rejilla 8 × 5, cifra por
celda, celda vacía en gris), y la fila de tarjetas se queda solo para lo que se
compra al proveedor. La paginación de hojas ya está hecha, así que es una
página más, no una hoja nueva.

## 9. Lo que deliberadamente no lleva

- **Azar en la cantidad de una receta.** El diseño ya es la decisión; que
  además falle una construcción pagada sería castigo doble.
- **Durabilidad o desgaste.** Obliga a mantener en vez de a diseñar.
- **Mercado con precios variables.** Añade una pantalla que vigilar sin añadir
  ninguna decisión de taller.
