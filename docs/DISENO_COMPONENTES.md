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
