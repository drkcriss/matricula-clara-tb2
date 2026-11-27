# -*- coding: utf-8 -*-
"""Deriva los scripts 01 y 02 del TB2 a partir de los scripts entregados en el TB1.

El DDL de las 17 tablas se conserva sin cambios: solo se sustituyen el nombre de la base,
la cabecera y el mensaje final. Así el esquema del TB2 es, por construcción, el del TB1.

Uso: python derivar_esquema_tb1.py <carpeta_scripts_tb1> <carpeta_sql_server_tb2>
"""
import os
import sys

origen, destino = sys.argv[1], sys.argv[2]
BASE_TB1 = "MatriculaClara_TB1_Prueba"
BASE_TB2 = "MatriculaClara_TB2_Dev"


def leer(nombre):
    with open(os.path.join(origen, nombre), encoding="utf-8-sig") as fh:
        return fh.read()


def escribir(nombre, texto):
    with open(os.path.join(destino, nombre), "w", encoding="utf-8-sig", newline="\r\n") as fh:
        fh.write(texto)


# ---------------------------------------------------------------- 01: creación del esquema
ddl = leer("01_crear_esquema_matriculaclara.sql").replace("\r\n", "\n")
lineas = ddl.split("\n")
inicio = next(i for i, l in enumerate(lineas) if l.startswith("IF @@TRANCOUNT"))
cuerpo = "\n".join(lineas[inicio:]).replace(BASE_TB1, BASE_TB2)
assert cuerpo.count("CREATE TABLE") == 17, cuerpo.count("CREATE TABLE")
assert cuerpo.count("FOREIGN KEY") == 24
assert cuerpo.count("CREATE UNIQUE INDEX") == 4
cabecera_01 = f"""-- Matrícula Clara | TB2 | Diseño de Base de Datos (1ASI0400) | NRC 16713
-- Script 01: base de desarrollo y esquema relacional en Microsoft SQL Server.
-- Crea la base {BASE_TB2} (separada de matriculaclara_tb1_prueba, que se conserva como evidencia del TB1)
-- y las mismas 17 tablas del TB1: 86 columnas, 17 PK, 24 FK, 16 UNIQUE, 18 CHECK, 3 DEFAULT y 4 índices únicos filtrados.
-- El DDL de las tablas es idéntico al entregado en el TB1 (lo deriva 03_fuentes/derivar_esquema_tb1.py).
-- Orden de ejecución: 01 esquema, 02 verificación, 03 carga, 04 verificación de datos, 05 objetos, 06 optimización.
USE master;
GO
IF DB_ID(N'{BASE_TB2}') IS NULL
    CREATE DATABASE {BASE_TB2};
GO
USE {BASE_TB2};
GO
"""
escribir("01_crear_base_y_esquema.sql", cabecera_01 + cuerpo.rstrip("\n") + "\nGO\n")

# ---------------------------------------------------------------- 02: verificación del esquema
ver = leer("02_verificar_esquema_matriculaclara.sql").replace("\r\n", "\n")
lineas = ver.split("\n")
inicio = next(i for i, l in enumerate(lineas) if l.startswith("IF @@TRANCOUNT"))
cuerpo = "\n".join(lineas[inicio:]).replace(BASE_TB1, BASE_TB2)
cabecera_02 = f"""-- Matrícula Clara | TB2 | Diseño de Base de Datos (1ASI0400) | NRC 16713
-- Script 02: verificación del esquema (solo lectura). Es la misma consulta del TB1 aplicada a {BASE_TB2}.
-- Contrasta tipos, nulabilidad, PK y las 24 relaciones con el diccionario del informe (sección 4.2.1.1).
-- Puede ejecutarse antes o después de cargar datos y de crear los objetos programables: solo cuenta tablas,
-- columnas y restricciones, así que los procedimientos, funciones, triggers, secuencias e índices de apoyo no la alteran.
USE {BASE_TB2};
GO
"""
escribir("02_verificar_esquema.sql", cabecera_02 + cuerpo.rstrip("\n") + "\nGO\n")
print("01 y 02 derivados del TB1 sin cambios en el DDL")
