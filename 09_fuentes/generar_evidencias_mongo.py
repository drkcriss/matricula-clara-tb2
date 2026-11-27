# -*- coding: utf-8 -*-
"""Matrícula Clara | TB2 | Ejecuta toda la parte de MongoDB y guarda la evidencia real.

Pasos: crea las colecciones (01), carga los datos (02), prueba la validación (03), ejecuta las 8 consultas (04)
y contrasta los totales con SQL Server.

Uso: python generar_evidencias_mongo.py <carpeta 02_mongodb> <carpeta 06_evidencias/mongodb> <mongosh.exe> [uri]
"""
import csv
import datetime
import json
import os
import re
import subprocess
import sys

BASE_SQL = "MatriculaClara_TB2_Dev"


def correr(args, cwd=None):
    r = subprocess.run(args, cwd=cwd, capture_output=True)
    texto = (r.stdout + r.stderr).decode("utf-8", errors="replace")
    return r.returncode, texto.replace("﻿", "").replace("\r\n", "\n").replace("\r", "\n")


def entre(texto, inicio, fin):
    m = re.search(re.escape(inicio) + r"\n(.*?)\n" + re.escape(fin), texto, flags=re.S)
    return m.group(1) if m else None


def main():
    dir_mongo, dir_ev, mongosh = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2]), sys.argv[3]
    uri = sys.argv[4] if len(sys.argv) > 4 else "mongodb://127.0.0.1:27017"
    reg, cons = os.path.join(dir_ev, "registros"), os.path.join(dir_ev, "consultas")
    for d in (reg, cons):
        os.makedirs(d, exist_ok=True)
        for f in os.listdir(d):
            os.remove(os.path.join(d, f))
    manifiesto = {"inicio": datetime.datetime.now().isoformat(timespec="seconds"), "uri": uri}

    salidas = {}
    for nombre in ["01_crear_colecciones.js", "02_cargar_datos.js", "03_pruebas_validacion.js", "04_consultas.js"]:
        codigo, salida = correr([mongosh, uri, "--quiet", "--file", nombre], cwd=dir_mongo)
        salidas[nombre] = salida
        visible = re.sub(r"RESULTADOS_JSON_INICIO\n.*?\nRESULTADOS_JSON_FIN\n", "", salida, flags=re.S)
        with open(os.path.join(reg, nombre.replace(".js", ".log")), "w", encoding="utf-8") as fh:
            fh.write(visible)
        if codigo != 0:
            print(salida[-2000:])
            raise SystemExit(f"FALLO en {nombre}")
        print("ok", nombre)

    _, version = correr([mongosh, uri, "--quiet", "--eval",
                         "print(JSON.stringify({mongodb: db.version(), mongosh: version(), "
                         "motor: db.serverStatus().storageEngine.name}))"])
    manifiesto["entorno"] = json.loads(version.strip().splitlines()[-1])

    # --- validación
    casos = json.loads(entre(salidas["03_pruebas_validacion.js"], "RESULTADOS_JSON_INICIO", "RESULTADOS_JSON_FIN"))
    with open(os.path.join(reg, "03_pruebas_validacion.csv"), "w", encoding="utf-8-sig", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(["caso", "coleccion", "descripcion", "esperado", "obtenido", "conforme"])
        for c in casos:
            w.writerow([c[k] for k in ("caso", "coleccion", "descripcion", "esperado", "obtenido", "conforme")])
    manifiesto["validacion"] = {"casos": len(casos), "conformes": sum(1 for c in casos if c["conforme"] == "SI")}

    # --- consultas: código, pregunta, técnica y resultado real
    resultados = json.loads(entre(salidas["04_consultas.js"], "RESULTADOS_JSON_INICIO", "RESULTADOS_JSON_FIN"))
    fuente = open(os.path.join(dir_mongo, "04_consultas.js"), encoding="utf-8").read()
    indice = []
    for m in re.finditer(r"^// >>> (M\d\d)\n(.*?)\n// <<<", fuente, flags=re.S | re.M):
        codigo, cuerpo = m.group(1), m.group(2)
        comentarios = [l[2:].strip() for l in cuerpo.splitlines() if l.startswith("//")]
        js = "\n".join(l for l in cuerpo.splitlines() if not l.startswith("//")).strip()
        with open(os.path.join(cons, f"{codigo}_resultado.json"), "w", encoding="utf-8") as fh:
            json.dump(resultados[codigo], fh, ensure_ascii=False, indent=1)
        indice.append({"codigo": codigo, "comentarios": comentarios, "js": js, "resultado": resultados[codigo]})
        print("ok", codigo)
    with open(os.path.join(cons, "indice_consultas.json"), "w", encoding="utf-8") as fh:
        json.dump(indice, fh, ensure_ascii=False, indent=1)

    # --- contraste con SQL Server
    _, sql = correr(["sqlcmd", "-S", ".", "-E", "-C", "-I", "-f", "65001", "-d", BASE_SQL, "-W", "-s", "|", "-h", "-1", "-Q",
                     "SET NOCOUNT ON; SELECT estado, COUNT(*) FROM dbo.solicitud_cambio GROUP BY estado ORDER BY estado; "
                     "SELECT 'SECCIONES', COUNT(*) FROM dbo.seccion WHERE id_periodo_academico = 3; "
                     "SELECT 'VACANTES', SUM(dbo.fn_vacantes_seccion(id_seccion)) FROM dbo.seccion WHERE id_periodo_academico = 3;"])
    en_sql = {l.split("|")[0]: int(l.split("|")[1]) for l in sql.splitlines() if "|" in l}
    _, mongo = correr([mongosh, uri + "/matricula_clara_tb2", "--quiet", "--eval",
                       "const r = {}; db.expediente_solicitud.aggregate([{$group:{_id:'$estado_referencial', n:{$sum:1}}}])"
                       ".forEach(d => r[d._id] = d.n); r.SECCIONES = db.oferta_seccion.countDocuments({}); "
                       "r.VACANTES = db.oferta_seccion.aggregate([{$group:{_id:null, v:{$sum:'$vacantes_referenciales.valor'}}}])"
                       ".toArray()[0].v; print(JSON.stringify(r))"])
    en_mongo = json.loads(mongo.strip().splitlines()[-1])
    contraste = [{"dato": k, "sql_server": en_sql.get(k), "mongodb": en_mongo.get(k),
                  "coincide": "SI" if en_sql.get(k) == en_mongo.get(k) else "NO"} for k in sorted(en_sql)]
    with open(os.path.join(reg, "05_contraste_con_sql_server.csv"), "w", encoding="utf-8-sig", newline="") as fh:
        w = csv.writer(fh)
        w.writerow(["dato", "sql_server", "mongodb", "coincide"])
        for c in contraste:
            w.writerow([c["dato"], c["sql_server"], c["mongodb"], c["coincide"]])
    manifiesto["contraste_con_sql_server"] = contraste
    manifiesto["fin"] = datetime.datetime.now().isoformat(timespec="seconds")
    with open(os.path.join(dir_ev, "manifiesto_ejecucion.json"), "w", encoding="utf-8") as fh:
        json.dump(manifiesto, fh, ensure_ascii=False, indent=1)
    print(json.dumps(manifiesto, ensure_ascii=False, indent=1))


if __name__ == "__main__":
    main()
