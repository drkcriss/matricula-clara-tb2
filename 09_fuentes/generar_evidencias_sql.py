# -*- coding: utf-8 -*-
"""Matrícula Clara | TB2 | Ejecuta toda la parte de SQL Server y guarda la evidencia real.

Pasos:
  1. Reconstruye MatriculaClara_TB2_Dev (scripts 00 a 05) y guarda el registro de cada script.
  2. Captura los planes de ejecución reales en tres momentos: sin índice, mejora 1 y mejora 2 (script 06).
  3. Ejecuta las pruebas transaccionales (07) y la prueba de concurrencia con dos sesiones (07b).
  4. Ejecuta las 12 consultas (08) y guarda cada resultado como texto y como CSV.
  5. Vuelve a reconstruir la base para dejarla en el estado inicial y registra el estado final.

Uso: python generar_evidencias_sql.py <carpeta 01_sql_server> <carpeta 06_evidencias/sql_server>
"""
import csv
import datetime
import json
import os
import re
import subprocess
import sys
import time

import plan_sql

BASE = "MatriculaClara_TB2_Dev"
SQLCMD = ["sqlcmd", "-S", ".", "-E", "-C", "-I", "-f", "65001"]


def correr(args, cwd=None, entrada=None):
    r = subprocess.run(args, cwd=cwd, capture_output=True, input=entrada)
    texto = (r.stdout + r.stderr).decode("utf-8", errors="replace")
    return r.returncode, texto.replace("﻿", "").replace("\r\n", "\n").replace("\r", "\n")


def script(carpeta, nombre, registro=None, detener=True):
    codigo, salida = correr(SQLCMD + ["-b", "-W", "-s", "|", "-i", nombre], cwd=carpeta)
    if registro:
        with open(registro, "w", encoding="utf-8") as fh:
            fh.write(salida)
    if codigo != 0 and detener:
        print(salida[-3000:])
        raise SystemExit(f"FALLO en {nombre}")
    return salida


def consulta(sql):
    codigo, salida = correr(SQLCMD + ["-d", BASE, "-W", "-s", "|", "-Q", "SET NOCOUNT ON; " + sql])
    return salida


def partir_resultados(texto):
    """Separa la salida de sqlcmd (-W -s "|") en conjuntos de resultados [(cabeceras, filas)] y mensajes."""
    lineas = texto.splitlines()
    patron = re.compile(r"^-+(\|-+)*$")
    conjuntos, mensajes, i = [], [], 0
    while i < len(lineas):
        if i + 1 < len(lineas) and patron.match(lineas[i + 1]) and lineas[i].strip():
            cab = lineas[i].split("|")
            filas, j = [], i + 2
            while j < len(lineas):
                if j + 1 < len(lineas) and patron.match(lineas[j + 1]):
                    break
                if lineas[j].strip() == "" or lineas[j].startswith(("Msg ", "Changed database", "Table '", " SQL Server", "SQL Server")):
                    break
                partes = lineas[j].split("|")
                if len(partes) != len(cab):
                    break
                filas.append(partes)
                j += 1
            conjuntos.append((cab, filas))
            i = j
        else:
            if lineas[i].strip():
                mensajes.append(lineas[i])
            i += 1
    return conjuntos, mensajes


def main():
    dir_sql, dir_ev = os.path.abspath(sys.argv[1]), os.path.abspath(sys.argv[2])
    reg, planes, cons = (os.path.join(dir_ev, x) for x in ("registros", "planes", "consultas"))
    for d in (reg, planes, cons):
        os.makedirs(d, exist_ok=True)
        for f in os.listdir(d):
            os.remove(os.path.join(d, f))
    manifiesto = {"inicio": datetime.datetime.now().isoformat(timespec="seconds")}

    # ------------------------------------------------------------------ 1. reconstrucción
    for nombre in ["00_reiniciar_base_desarrollo.sql", "01_crear_base_y_esquema.sql", "02_verificar_esquema.sql",
                   "03_cargar_datos.sql", "04_verificar_datos.sql", "05_objetos_programables.sql"]:
        t0 = time.time()
        script(dir_sql, nombre, os.path.join(reg, nombre.replace(".sql", ".log")))
        print(f"ok {nombre} ({time.time() - t0:.1f} s)")

    entorno = consulta("SELECT CAST(SERVERPROPERTY('ProductVersion') AS VARCHAR(30)) AS version, "
                       "CAST(SERVERPROPERTY('Edition') AS VARCHAR(60)) AS edicion, @@SERVERNAME AS servidor, "
                       "DB_NAME() AS base, SUSER_SNAME() AS inicio_sesion, "
                       "CONVERT(VARCHAR(19), SYSDATETIME(), 120) AS fecha_servidor;")
    cab, filas = partir_resultados(entorno)[0][0]
    manifiesto["entorno"] = dict(zip(cab, filas[0]))

    # ------------------------------------------------------------------ 2. planes de ejecución
    captura = os.path.join(dir_sql, "06b_capturar_planes.sql")

    def capturar(prefijo):
        salida = plan_sql.ejecutar(captura, BASE)
        encontrados = re.findall(r"<ShowPlanXML.*?</ShowPlanXML>", salida, flags=re.S)
        informe = []
        for n, plan in enumerate(encontrados, start=1):
            ruta = os.path.join(planes, f"{prefijo}_{'consulta_A' if n == 1 else 'consulta_B' if n == len(encontrados) else 'aux%d' % n}.sqlplan")
            with open(ruta, "w", encoding="utf-16") as fh:
                fh.write(plan)
            informe.append(f"### {os.path.basename(ruta)}")
            informe.extend(plan_sql.resumen_operadores(plan))
        with open(os.path.join(planes, f"{prefijo}_resumen_operadores.txt"), "w", encoding="utf-8") as fh:
            fh.write("\n".join(informe) + "\n")
        return informe

    capturar("1_antes")
    correr(SQLCMD + ["-b", "-d", BASE, "-Q",
                     "CREATE NONCLUSTERED INDEX ix_inscripcion_seccion_seccion_vigente ON dbo.inscripcion_seccion (id_seccion) "
                     "WHERE fecha_fin IS NULL;"])
    capturar("2_mejora1")
    script(dir_sql, "06_optimizacion_plan_ejecucion.sql", os.path.join(reg, "06_optimizacion_plan_ejecucion.log"))
    capturar("3_mejora2")
    print("ok planes de ejecucion")

    # ------------------------------------------------------------------ 3. pruebas
    script(dir_sql, "07_pruebas_transaccionales.sql", os.path.join(reg, "07_pruebas_transaccionales.log"))
    salida = open(os.path.join(reg, "07_pruebas_transaccionales.log"), encoding="utf-8").read()
    conjuntos, _ = partir_resultados(salida)
    for cab, filas in conjuntos:
        if cab[:2] == ["caso", "descripcion"]:
            with open(os.path.join(reg, "07_pruebas_transaccionales.csv"), "w", encoding="utf-8-sig", newline="") as fh:
                w = csv.writer(fh)
                w.writerow(cab)
                w.writerows(filas)
            manifiesto["pruebas"] = {"casos": len(filas), "conformes": sum(1 for f in filas if f[-1] == "SI")}
    print("ok pruebas", manifiesto.get("pruebas"))

    # ------------------------------------------------------------------ 4. consultas
    texto = open(os.path.join(dir_sql, "08_consultas.sql"), encoding="utf-8-sig").read()
    bloques = re.split(r"^-- >>> (S\d\d)\s*$", texto, flags=re.M)
    indice = []
    for k in range(1, len(bloques), 2):
        codigo, cuerpo = bloques[k], bloques[k + 1]
        cuerpo = cuerpo.split("\nGO")[0].strip("\n")
        comentarios = [l[2:].strip() for l in cuerpo.splitlines() if l.startswith("--")]
        sql = "\n".join(l for l in cuerpo.splitlines() if not l.startswith("--")).strip()
        temporal = os.path.join(cons, f"{codigo}.sql")
        with open(temporal, "w", encoding="utf-8-sig") as fh:
            fh.write("SET NOCOUNT ON;\n" + sql + "\n")
        t0 = time.time()
        _, salida = correr(SQLCMD + ["-d", BASE, "-W", "-s", "|", "-i", f"{codigo}.sql"], cwd=cons)
        ms = int((time.time() - t0) * 1000)
        with open(os.path.join(cons, f"{codigo}_salida.txt"), "w", encoding="utf-8") as fh:
            fh.write(salida)
        conjuntos, mensajes = partir_resultados(salida)
        for n, (cab, filas) in enumerate(conjuntos, start=1):
            sufijo = "" if len(conjuntos) == 1 else f"_{n}"
            with open(os.path.join(cons, f"{codigo}{sufijo}.csv"), "w", encoding="utf-8-sig", newline="") as fh:
                w = csv.writer(fh)
                w.writerow(cab)
                w.writerows(filas)
        indice.append({"codigo": codigo, "comentarios": comentarios, "sql": sql,
                       "filas": [len(f) for _, f in conjuntos], "mensajes": mensajes, "ms": ms})
        print(f"ok {codigo}: {[len(f) for _, f in conjuntos]} filas, {ms} ms")
    with open(os.path.join(cons, "indice_consultas.json"), "w", encoding="utf-8") as fh:
        json.dump(indice, fh, ensure_ascii=False, indent=1)

    # ------------------------------------------------------------------ 5. concurrencia y estado final
    codigo, salida = correr(["cmd", "/c", ".\\07b_ejecutar_concurrencia.cmd"], cwd=dir_sql)
    if "52013" not in salida:
        print(salida)
        raise SystemExit("La prueba de concurrencia no produjo el resultado esperado")
    with open(os.path.join(reg, "07b_concurrencia_dos_sesiones.log"), "w", encoding="utf-8") as fh:
        fh.write(salida)
    print("ok concurrencia")
    for nombre in ["00_reiniciar_base_desarrollo.sql", "01_crear_base_y_esquema.sql", "03_cargar_datos.sql",
                   "05_objetos_programables.sql", "06_optimizacion_plan_ejecucion.sql"]:
        script(dir_sql, nombre)
    script(dir_sql, "02_verificar_esquema.sql", os.path.join(reg, "99_estado_final_02_verificar_esquema.log"))
    script(dir_sql, "04_verificar_datos.sql", os.path.join(reg, "99_estado_final_04_verificar_datos.log"))
    inventario = consulta(
        "SELECT o.type_desc AS tipo, o.name AS objeto FROM sys.objects o WHERE o.is_ms_shipped = 0 "
        "AND o.type IN ('U','SO','FN','IF','P','TR') ORDER BY o.type_desc, o.name; "
        "SELECT t.name AS tabla, SUM(ps.row_count) AS filas FROM sys.tables t JOIN sys.dm_db_partition_stats ps "
        "ON ps.object_id = t.object_id AND ps.index_id IN (0,1) GROUP BY t.name ORDER BY t.name; "
        "SELECT i.name AS indice, OBJECT_NAME(i.object_id) AS tabla, i.type_desc AS tipo, i.is_unique AS es_unico, "
        "ISNULL(i.filter_definition, '') AS filtro FROM sys.indexes i JOIN sys.tables t ON t.object_id = i.object_id "
        "WHERE i.has_filter = 1 ORDER BY tabla, indice;")
    with open(os.path.join(reg, "99_estado_final_inventario.log"), "w", encoding="utf-8") as fh:
        fh.write(inventario)
    manifiesto["fin"] = datetime.datetime.now().isoformat(timespec="seconds")
    with open(os.path.join(dir_ev, "manifiesto_ejecucion.json"), "w", encoding="utf-8") as fh:
        json.dump(manifiesto, fh, ensure_ascii=False, indent=1)
    print(json.dumps(manifiesto, ensure_ascii=False, indent=1))


if __name__ == "__main__":
    main()
