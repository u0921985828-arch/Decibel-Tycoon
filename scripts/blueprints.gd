class_name Blueprints
extends RefCounted
## PLANOS de los muebles, en milímetros. Cada pieza se construye a partir de
## estos datos (ver WorldBuilder._build_blueprint) y las hojas de planos
## (tools/blueprint_sheet.gd) se dibujan desde los mismos datos, así plano y
## modelo no se pueden desviar.
##
## Origen: centro de la huella en el suelo. X = ancho, Y = altura, Z = fondo.
## Cada pieza: {"id", "shape": "box"|"cyl", "pos": [x,y,z] (centro), "size":
## [x,y,z] (box) o [radio, alto] (cyl), "mat": clave de material o color "#rrggbb",
## "rot": [x,y,z] en grados (opcional)}.

const MESA_DISENO := {
	"name": "Mesa de diseño",
	"size": [950, 850, 1900],
	"parts": [
		{"id": "tablero", "shape": "box", "pos": [0, 830, 0], "size": [950, 40, 1900], "mat": "#394150"},
		{"id": "canto_oeste", "shape": "box", "pos": [-467, 830, 0], "size": [16, 44, 1904], "mat": "metal_dark"},
		{"id": "canto_este", "shape": "box", "pos": [467, 830, 0], "size": [16, 44, 1904], "mat": "metal_dark"},
		{"id": "pata_nw", "shape": "box", "pos": [-400, 405, -850], "size": [60, 810, 60], "mat": "metal_dark"},
		{"id": "pata_ne", "shape": "box", "pos": [400, 405, -850], "size": [60, 810, 60], "mat": "metal_dark"},
		{"id": "pata_sw", "shape": "box", "pos": [-400, 405, 850], "size": [60, 810, 60], "mat": "metal_dark"},
		{"id": "pata_se", "shape": "box", "pos": [400, 405, 850], "size": [60, 810, 60], "mat": "metal_dark"},
		{"id": "travesano_oeste", "shape": "box", "pos": [-400, 760, 0], "size": [30, 90, 1640], "mat": "metal_dark"},
		{"id": "travesano_este", "shape": "box", "pos": [400, 760, 0], "size": [30, 90, 1640], "mat": "metal_dark"},
		{"id": "travesano_norte", "shape": "box", "pos": [0, 760, -850], "size": [740, 90, 30], "mat": "metal_dark"},
		{"id": "travesano_sur", "shape": "box", "pos": [0, 760, 850], "size": [740, 90, 30], "mat": "metal_dark"},
		{"id": "estante_inferior", "shape": "box", "pos": [0, 180, 0], "size": [740, 25, 1640], "mat": "#2e3541"},
		{"id": "nivel_nw", "shape": "cyl", "pos": [-400, 10, -850], "size": [24, 20], "mat": "metal"},
		{"id": "nivel_ne", "shape": "cyl", "pos": [400, 10, -850], "size": [24, 20], "mat": "metal"},
		{"id": "nivel_sw", "shape": "cyl", "pos": [-400, 10, 850], "size": [24, 20], "mat": "metal"},
		{"id": "nivel_se", "shape": "cyl", "pos": [400, 10, 850], "size": [24, 20], "mat": "metal"},
		{"id": "cajon_frente_1", "shape": "box", "pos": [-478, 690, -430], "size": [20, 120, 760], "mat": "#454d5e"},
		{"id": "cajon_frente_2", "shape": "box", "pos": [-478, 690, 430], "size": [20, 120, 760], "mat": "#454d5e"},
		{"id": "tirador_1", "shape": "box", "pos": [-498, 690, -430], "size": [14, 14, 220], "mat": "metal"},
		{"id": "tirador_2", "shape": "box", "pos": [-498, 690, 430], "size": [14, 14, 220], "mat": "metal"},
		{"id": "tornillo_nw", "shape": "cyl", "pos": [-400, 846, -850], "size": [15, 12], "mat": "metal"},
		{"id": "tornillo_ne", "shape": "cyl", "pos": [400, 846, -850], "size": [15, 12], "mat": "metal"},
		{"id": "tornillo_sw", "shape": "cyl", "pos": [-400, 846, 850], "size": [15, 12], "mat": "metal"},
		{"id": "tornillo_se", "shape": "cyl", "pos": [400, 846, 850], "size": [15, 12], "mat": "metal"},
	],
}
