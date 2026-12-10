# Pendiente

Ideas y encargos que están sobre la mesa, con lo que haría falta para cada uno.
Orden propuesto arriba del todo; lo de abajo no está descartado, está en cola.

## A. Lo básico que a un juego le falta aquí

1. **Resalte al apuntar.** Hoy, mirar un objeto solo cambia un texto abajo
   (`show_look_prompt`). Falta contorno o brillo en el objeto apuntado y una
   etiqueta flotante sobre él. Es lo que más cambia la sensación por lo poco que
   cuesta: un material de contorno y un `Label3D`.
2. **Confirmación de lo que pasa.** Partículas o chispa al girar la dinamo, al
   comprar y al terminar un trabajo. Hoy solo hay sonido y un aviso de texto.
3. **Pausa de verdad.** Abrir el menú no detiene nada; un juego con tiempo de
   taller necesita decidir si pausa o no, y decirlo.
4. **Sonido con sitio.** Los efectos son globales (`sfx.gd`); la dinamo, el
   desguace y la línea deberían sonar desde donde están.
5. **Guardado visible.** Se guarda cada 5 s en silencio; falta avisar y poder
   guardar a mano.
6. **Primera partida.** ~~La guía son tres frases; falta que el taller empiece
   más vacío y se vaya llenando, que es lo que enseña sin texto.~~ Hecho para
   las herramientas: antes eran gratis y estaban montadas desde el minuto 1;
   ahora cada una tiene un coste en W (`GameState.TOOLS[id].cost`, un primer
   ajuste de equilibrio) y su pieza en el mundo está oculta
   (`_tool_prop_nodes` en `world_builder.gd`) hasta que se compra. Lo que
   queda de este punto: el resto del taller (estación de escucha, línea de
   montaje, aparatos hallados) sigue montado entero desde el principio.
7. **Opciones que faltan**: ~~invertir eje, campo de visión~~ hechas,
   ~~tamaño de interfaz~~ hecho (solo para encoger, 80–100%: agrandar desde
   el centro sacaba del encuadre los paneles anclados a una esquina con
   margen fijo — ver `_apply_ui_scale` en `ui.gd`). Queda volumen de
   música aparte: no hay sistema de música, solo `sfx.gd` (efectos), así
   que ese ajuste no controlaría nada todavía.

## B. La furgoneta

**Hecho una primera parte** (la más barata de las cuatro de abajo): al llegar
un lote de desguace, la furgoneta da un pequeño rebote de suspensión y los
faros destellan un momento (`_van_arrival_fx` en `world_builder.gd`), con su
propio sonido ("arrival" en `sfx.gd`) — para que "llegar" se note en el patio
y no solo en el contador del contenedor. Y la guantera: un `Interactable`
("glovebox") en la furgoneta enseña, cada vez que se abre, una nota distinta
del dueño anterior del taller (`GameState.GLOVEBOX_NOTES`, se persiste qué
nota toca). Sigue sin pasar: la furgoneta no trae/lleva nada de verdad (los
lotes se siguen generando por temporizador, la furgoneta solo "finge" que
acaba de traerlo) ni hay mecánica de ruta — eso sí pide diseño nuevo, no solo
una reacción visual, y queda abierto como antes.

Hoy es decorado. Lo que pide: que sirva para algo y que tenga historia.
Propuesta a desarrollar, no cerrada:

- **Qué hace**: trae los lotes de desguace (hoy aparecen de la nada) y se lleva
  los pedidos grandes. Verla llegar y descargar es lo que da ritmo al patio.
- **Interior**: cabina y caja abiertas, con sitio para transportar modelos; una
  mecánica de "ruta" que cambia qué lotes llegan según adónde vayas.
- **Luces y físicas**: faros encendidos al llegar, puertas que abren, caja que
  se descarga. Nada de conducción libre; es una escena, no un simulador.
- **Historia**: es la furgoneta del taller anterior. Guantera con papeles del
  dueño antiguo, que es por donde entraría cualquier hilo narrativo.

## C. Auditoría de colocación

Verificar, objeto por objeto: alturas (nada flotando ni hundido), direcciones
(nada girado 90°), rutas de cable (que salgan de un sitio y lleguen a otro),
huellas sólidas (que ninguna se cruce con otra ni con el paso), y que las
herramientas y sus piezas estén construidas donde dicen estar.

Hecho hasta ahora: iconos de interfaz (18 medidos, desfase 0).

**Intento 1 (collider)**: recorrer `CollisionShape3D` del árbol. Resultado: 18
aciertos, todos de -0.05 a -0.10, y todos son formas de `Area3D` de
interacción (zonas de clic), no cuerpos físicos — el mundo no tiene
`StaticBody3D` de suelo ni paredes; la colisión real del jugador es el sistema
de huellas 2D a mano en `world_data.gd`. Ese margen hacia abajo es a propósito
(zona de clic más generosa cerca del suelo), no un fallo. Conclusión: auditar
colisión no sirve aquí.

**Intento 2 (malla visual, el bueno)**: recorrer todos los `MeshInstance3D` del
árbol, AABB real transformado a mundo (las 8 esquinas, por si hay rotación), y
listar los que bajan de y=-0.05. Resultado sobre el mundo 3D entero: un solo
aciento, a -0.075 — la carcasa del motor de la sierra de banco
(`world_builder.gd`, caso `"sierra_banco"`), que a propósito cuelga algo por
debajo de la bancada (como en una sierra de mesa real). El resto del mundo
(todo lo que no sean los `SubViewport` de los iconos de interfaz, que el
mismo script lista aparte y no cuentan aquí) está limpio. **Huellas
cruzadas**: las 11 huellas sólidas (`BENCH/SHELF/TABLE/STOOL/BIN/YARD_*/
SALVAGE_FOOT`) comprobadas por pares — ninguna se cruza con otra, furgoneta
ya alargada incluida.

**Intento 3 (direcciones y cables)**: barrido visual por los 7 puntos de vista
ya definidos en `WorldData.waypoints()` (overview, banco, estantería, mesa,
desguace, línea, escucha) — nada se lee girado de lado por error; los `PI/2`
en el código son la forma normal de tumbar cilindros/conos (mangos, cañones
de herramienta), no fallos. Las 11 llamadas a `_rod_between`/
`_build_power_run` revisadas una a una: cada cable va de un aparato a otro o
a un enchufe de pared, salvo los 3 cordones sueltos del suelo junto al banco,
que son a propósito (extremos al azar, decorativos, comentados como tal en
el código). Apartado C cerrado: no quedan pendientes.

**Arreglado**: el patio salía sobreexpuesto, blanco puro, mirando hacia fuera
desde la puerta. Aislado por comparación A/B (glow sí / fog sí, por
separado) a `glow_intensity`/`glow_strength` del `WorldEnvironment`
(0.5/0.9 saturaban un área grande de cielo de fondo; el umbral HDR, probado
hasta 2.5, no cambiaba nada). Bajados a 0.15/0.5 — los glows pequeños
intencionados (bombillas, pantallas, LEDs) se siguen viendo bien.

## D. Diseñado y sin implementar

- Componentes, rarezas y chatarra: `docs/DISENO_COMPONENTES.md`.
- Puestos, herramientas y amueblado: `docs/DISENO_TALLER.md`, pasos 3 a 6.
