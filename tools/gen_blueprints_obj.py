#!/usr/bin/env python3
"""docs/planos/*.json (tools/bake_blueprints.gd) -> scripts/blueprints_obj.gd
Planos de aparatos y herramientas como DATOS (mm). El mundo se construye desde ellos."""
import json, glob, os
def r(v): return round(v, 1)
def part(p, i, rareza):
    f = p["forma"]; o = {"id": "%02d_%s" % (i, f), "pos": p["pos_mm"]}
    if f == "caja": o.update(shape="box", size=p["medidas_mm"])
    elif f in ("cilindro", "cono"): o.update(shape="cyl", size=[p["radio_sup_mm"], p["radio_inf_mm"], p["alto_mm"]])
    elif f == "esfera": o.update(shape="sphere", size=[p["radio_mm"]])
    elif f == "capsula": o.update(shape="capsule", size=[p["radio_mm"], p["alto_mm"]])
    elif f == "toro": o.update(shape="torus", size=[p["radio_int_mm"], p["radio_ext_mm"]])
    elif f == "plano": o.update(shape="plane", size=p["medidas_mm"])
    else: raise SystemExit("forma no soportada " + f)
    if "giro_grados" in p: o["rot"] = p["giro_grados"]
    m = p.get("material", {})
    mat = {"c": m.get("color", "#808080"), "r": m.get("rugosidad", 0.7)}
    if "metal" in m: mat["m"] = m["metal"]
    if "emision" in m:
        if rareza: mat = "rareza"
        else: mat["e"] = m["emision"]
    o["mat"] = mat
    return o
def block(prefix, rareza):
    out = {}
    for f in sorted(glob.glob("docs/planos/%s_*.json" % prefix)):
        d = json.load(open(f)); k = d["id"].split("_", 1)[1]
        out[k] = {"name": d["titulo"], "size": [d["caja"]["ancho"], d["caja"]["alto"], d["caja"]["fondo"]],
                  "parts": [part(p, i, rareza) for i, p in enumerate(d["piezas"])]}
    return out
def lit(v, ind=0):
    pad = "\t" * ind
    if isinstance(v, dict):
        if not v: return "{}"
        return "{\n" + "".join('%s\t"%s": %s,\n' % (pad, k, lit(x, ind + 1)) for k, x in v.items()) + pad + "}"
    if isinstance(v, list):
        if all(not isinstance(x, (dict, list)) for x in v): return "[" + ", ".join(lit(x) for x in v) + "]"
        return "[\n" + "".join("%s\t%s,\n" % (pad, lit(x, ind + 1)) for x in v) + pad + "]"
    if isinstance(v, str): return json.dumps(v)
    if isinstance(v, bool): return "true" if v else "false"
    return repr(v)
src = ("class_name BlueprintsObj\nextends RefCounted\n## GENERADO por tools/gen_blueprints_obj.py desde docs/planos/*.json — editar a mano está permitido:\n"
       "## el mundo se construye desde estos planos (mm; origen = base del objeto). \"rareza\" = material de la franja de rareza.\n\n"
       "const APARATOS := %s\n\nconst HERRAMIENTAS := %s\n" % (lit(block("aparato", True)), lit(block("herramienta", False))))
open("scripts/blueprints_obj.gd", "w").write(src)
print(len(src))
