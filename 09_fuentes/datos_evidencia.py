# -*- coding: utf-8 -*-
"""Lee la evidencia real generada por generar_evidencias_sql.py y generar_evidencias_mongo.py.

El informe y la presentación toman de aquí todas las cifras y resultados: nada se escribe a mano.
"""
import csv
import json
import os
import re


def _csv(ruta):
    with open(ruta, encoding="utf-8-sig", newline="") as fh:
        filas = list(csv.reader(fh))
    return filas[0], filas[1:]


def _tabla_de_log(texto, primera_cabecera):
    """Extrae del registro de sqlcmd (-W -s "|") el conjunto de resultados cuya cabecera empieza por primera_cabecera."""
    lineas = texto.splitlines()
    for i, linea in enumerate(lineas):
        if linea.startswith(primera_cabecera + "|") and i + 1 < len(lineas) and set(lineas[i + 1]) <= set("-|"):
            cab = linea.split("|")
            filas = []
            for l in lineas[i + 2:]:
                partes = l.split("|")
                if len(partes) != len(cab):
                    break
                filas.append(partes)
            return cab, filas
    raise KeyError(primera_cabecera)


def cargar(raiz):
    art = os.path.join(raiz, "02_artefactos")
    ev_sql = os.path.join(art, "06_evidencias", "sql_server")
    ev_mon = os.path.join(art, "06_evidencias", "mongodb")
    leer = lambda *p: open(os.path.join(*p), encoding="utf-8").read()
    D = {}

    D["generacion"] = json.loads(leer(art, "01_sql_server", "datos_csv", "_resumen_generacion.json"))
    D["sql"] = json.loads(leer(ev_sql, "manifiesto_ejecucion.json"))
    D["mongo"] = json.loads(leer(ev_mon, "manifiesto_ejecucion.json"))

    # --- verificación del esquema y de los datos
    D["esquema"] = _tabla_de_log(leer(ev_sql, "registros", "99_estado_final_02_verificar_esquema.log"), "Metric")
    D["reglas"] = _tabla_de_log(leer(ev_sql, "registros", "99_estado_final_04_verificar_datos.log"), "codigo")
    inv = leer(ev_sql, "registros", "99_estado_final_inventario.log")
    D["objetos"] = _tabla_de_log(inv, "tipo")
    D["filas_por_tabla"] = _tabla_de_log(inv, "tabla")
    D["indices_filtrados"] = _tabla_de_log(inv, "indice")

    # --- pruebas
    D["pruebas"] = _csv(os.path.join(ev_sql, "registros", "07_pruebas_transaccionales.csv"))
    reg07 = leer(ev_sql, "registros", "07_pruebas_transaccionales.log")
    D["pruebas_entorno"] = _tabla_de_log(reg07, "fecha_ejecucion")
    D["pruebas_estado"] = _tabla_de_log(reg07, "estudiantes_de_prueba")
    conc = leer(ev_sql, "registros", "07b_concurrencia_dos_sesiones.log")
    D["concurrencia_lineas"] = [l for l in conc.splitlines() if re.match(r"^[AB] \d\d:", l)]
    D["concurrencia_espera_ms"] = int(re.search(r"esperó (\d+) ms", conc).group(1))
    D["concurrencia_estado"] = _tabla_de_log(conc, "curso")
    D["concurrencia_estudiantes"] = _tabla_de_log(conc, "estudiante")

    # --- optimización
    opt = leer(ev_sql, "registros", "06_optimizacion_plan_ejecucion.log")
    momentos = {}
    for clave in ("1 ANTES", "2 MEJORA 1", "3 MEJORA 2"):
        ini = opt.index(f"--- {clave} | consulta A")
        medio = opt.index(f"--- {clave} | consulta B")
        fin = opt.index(f"{clave}|", medio + 10)
        bloque_a, bloque_b = opt[ini:medio], opt[medio:fin + 60]
        lecturas_b = {m.group(1): int(m.group(2))
                      for m in re.finditer(r"Table '(\w+)'\. Scan count \d+, logical reads (\d+)", bloque_b)}
        lecturas_b.pop("Workfile", None)
        momentos[clave] = {
            "a_lecturas": int(re.search(r"Table 'inscripcion_seccion'\. Scan count \d+, logical reads (\d+)", bloque_a).group(1)),
            "b_lecturas": lecturas_b,
            "b_total": sum(lecturas_b.values()),
            "bucle_ms": int(re.search(re.escape(clave) + r"\|(\d+)\|(\d+)", opt[medio:]).group(2)),
            "bucle_consultas": int(re.search(re.escape(clave) + r"\|(\d+)\|(\d+)", opt[medio:]).group(1)),
            "inscritos": int(re.search(re.escape(clave) + r"\|(\d+)\n", bloque_a).group(1)),
        }
    D["opt"] = momentos
    D["opt_indices"] = _tabla_de_log(opt[opt.index("=== 4."):], "indice")
    D["opt_estadistica"] = _tabla_de_log(opt[opt.index("=== 4."):], "filas_en_la_estadistica")
    D["opt_densidad"] = _tabla_de_log(opt[opt.index("=== 4."):], "secciones_con_vigentes")
    planes = {}
    for pref in ("1_antes", "2_mejora1", "3_mejora2"):
        txt = leer(ev_sql, "planes", f"{pref}_resumen_operadores.txt")
        partes = re.split(r"^### ", txt, flags=re.M)
        sec_a = next(p for p in partes if "consulta_A" in p.split("\n")[0])
        sec_b = next(p for p in partes if "consulta_B" in p.split("\n")[0])
        planes[pref] = {
            "a_costo": float(re.search(r"costo estimado ([\d.]+)", sec_a).group(1)),
            "a_operadores": [l.rstrip() for l in sec_a.splitlines()[2:] if l.strip()],
            "b_costo": float(re.search(r"costo estimado ([\d.]+)", sec_b).group(1)),
            "b_operadores": [l.rstrip() for l in sec_b.splitlines()[2:] if l.strip()],
        }
    D["planes"] = planes

    # --- consultas SQL
    idx = json.loads(leer(ev_sql, "consultas", "indice_consultas.json"))
    for q in idx:
        q["resultados"] = []
        n = len(q["filas"])
        for k in range(1, n + 1):
            sufijo = "" if n == 1 else f"_{k}"
            q["resultados"].append(_csv(os.path.join(ev_sql, "consultas", f"{q['codigo']}{sufijo}.csv")))
        q["pregunta"] = " ".join(c for c in _campo(q["comentarios"], "Pregunta"))
        q["tecnica"] = " ".join(c for c in _campo(q["comentarios"], "Técnica"))
    D["consultas_sql"] = {q["codigo"]: q for q in idx}

    # --- MongoDB
    D["validacion"] = _csv(os.path.join(ev_mon, "registros", "03_pruebas_validacion.csv"))
    D["contraste"] = _csv(os.path.join(ev_mon, "registros", "05_contraste_con_sql_server.csv"))
    idxm = json.loads(leer(ev_mon, "consultas", "indice_consultas.json"))
    for q in idxm:
        q["pregunta"] = " ".join(_campo(q["comentarios"], "Pregunta"))
        q["tecnica"] = " ".join(_campo(q["comentarios"], "Técnica"))
    D["consultas_mongo"] = {q["codigo"]: q for q in idxm}
    D["mongo_carga"] = leer(ev_mon, "registros", "02_cargar_datos.log")
    D["mongo_colecciones"] = leer(ev_mon, "registros", "01_crear_colecciones.log")
    return D


def _campo(comentarios, nombre):
    """Devuelve las líneas del comentario que pertenecen a "Pregunta:" o "Técnica:" (con sus continuaciones)."""
    salida, dentro = [], False
    for c in comentarios:
        if c.startswith(nombre + ":"):
            dentro = True
            salida.append(c[len(nombre) + 1:].strip())
        elif re.match(r"^(Pregunta|Técnica):", c):
            dentro = False
        elif dentro:
            salida.append(c.strip())
    return salida


def miles(n):
    return f"{int(n):,}".replace(",", " ")


if __name__ == "__main__":
    import sys
    d = cargar(sys.argv[1])
    print(json.dumps({k: d[k] for k in ("opt", "concurrencia_lineas", "concurrencia_espera_ms")}, ensure_ascii=False, indent=1))
    print(d["planes"]["3_mejora2"]["a_operadores"])
    print(d["consultas_sql"]["S01"]["pregunta"], "|", d["consultas_sql"]["S01"]["tecnica"])
    print(d["consultas_mongo"]["M07"]["pregunta"])
    print(d["esquema"][1][:3], d["objetos"][1][:3], len(d["pruebas"][1]), len(d["validacion"][1]))
