# -*- coding: utf-8 -*-
"""Matrícula Clara | TB2 | Completa el modelo que Hackolade generó por ingeniería inversa de los JSON Schema.

El comando `revengjson` lee JSON Schema estándar, que no distingue los tipos BSON. Este script devuelve al modelo
los tipos que aplica MongoDB (objectId, int32, double, date), tomados del validador exportado de cada colección, y
agrega la relación evento_solicitud.id_solicitud_cambio -> expediente_solicitud.id_solicitud_cambio.

Uso: python ajustar_modelo_hackolade.py <modelo.hck.json> <carpeta esquemas_exportados>
"""
import json
import os
import sys
import uuid


def tipo_bson(esquema):
    t = esquema.get("bsonType")
    return t if isinstance(t, list) else [t] if t else []


def ajustar_campo(campo, ref, cuenta):
    tipos = tipo_bson(ref)
    if campo.get("name") == "_id" or "objectId" in tipos:
        campo["type"] = "objectId"
        campo.pop("pattern", None)
        cuenta["objectId"] += 1
    elif "date" in tipos:
        campo["type"] = "date"
        campo.pop("format", None)
        cuenta["date"] += 1
    elif campo.get("type") == "numeric":
        campo["mode"] = "double" if "double" in tipos else "integer32"
        cuenta[campo["mode"]] += 1
    hijos = campo.get("properties")
    if campo.get("type") == "document" and isinstance(hijos, list):
        ajustar(hijos, ref, cuenta)
    elif campo.get("type") == "array" and isinstance(hijos, list):
        for item in hijos:                 # en el modelo, los elementos del arreglo van en "properties"
            ajustar_campo(item, ref.get("items", {}), cuenta)


def ajustar(campos, esquema, cuenta):
    props = esquema.get("properties", {})
    for campo in campos:
        ajustar_campo(campo, props.get(campo.get("name"), {}), cuenta)


def main():
    ruta, carpeta = sys.argv[1], sys.argv[2]
    modelo = json.load(open(ruta, encoding="utf-8"))
    cuenta = {"objectId": 0, "date": 0, "integer32": 0, "double": 0}
    por_nombre = {}
    for col in modelo["collections"]:
        nombre = col["collectionName"]
        por_nombre[nombre] = col
        validador = json.load(open(os.path.join(carpeta, f"{nombre}.validador_mongodb.json"), encoding="utf-8"))
        esquema = validador["$and"][0]["$jsonSchema"] if "$and" in validador else validador["$jsonSchema"]
        ajustar(col["properties"], esquema, cuenta)

    padre, hijo = por_nombre["expediente_solicitud"], por_nombre["evento_solicitud"]
    campo_padre = next(p for p in padre["properties"] if p["name"] == "id_solicitud_cambio")
    campo_hijo = next(p for p in hijo["properties"] if p["name"] == "id_solicitud_cambio")
    if not any(r.get("childCollection") == hijo["GUID"] for r in modelo["relationships"]):
        rel = str(uuid.uuid4())
        modelo["relationships"].append({
            "name": "fk_expediente_solicitud_to_evento_solicitud", "relationshipType": "Foreign Key",
            "parentField": [[padre["GUID"], campo_padre["GUID"]]], "parentCardinality": "1",
            "childField": [[hijo["GUID"], campo_hijo["GUID"]]], "isActivated": True, "childCardinality": "0..n",
            "GUID": rel, "parentCollection": padre["GUID"], "childCollection": hijo["GUID"]})
        campo_padre.setdefault("childRelationships", []).append(rel)
        campo_hijo.update({"relationshipType": "Foreign Key", "foreignCollection": padre["GUID"],
                           "foreignField": [padre["GUID"], campo_padre["GUID"]], "parentRelationship": rel})
    # Las tres colecciones validan con nivel estricto y acción de error (como en 01_crear_colecciones.js).
    for col in modelo["collections"]:
        col["validationLevel"], col["validationAction"] = "Strict", "Error"
    # Diagrama: las tres colecciones lado a lado, con el expediente en el centro.
    cajas = {c["GUID"]: c for c in modelo["settings"]["centralPane"]["dbLevel"]["erd"]}
    x = 1064
    for nombre in ("oferta_seccion", "expediente_solicitud", "evento_solicitud"):
        caja = cajas[por_nombre[nombre]["GUID"]]
        caja["x"], caja["y"] = x, 1064
        x += caja["width"] + 150
    with open(ruta, "w", encoding="utf-8") as fh:
        json.dump(modelo, fh, ensure_ascii=False, indent=4)
    print("tipos ajustados:", cuenta, "| relaciones:", len(modelo["relationships"]))


if __name__ == "__main__":
    main()
