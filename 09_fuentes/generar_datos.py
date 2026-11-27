# -*- coding: utf-8 -*-
"""Matrícula Clara | TB2 | Generador de datos sintéticos.

Simula tres periodos académicos respetando las reglas RN01-RN13 del informe y escribe:
  - el script de carga de SQL Server (INSERT por lotes),
  - los mismos datos en CSV (una tabla por archivo),
  - los documentos de MongoDB (Extended JSON) derivados de esos mismos datos.

Todos los nombres, códigos, correos y fechas son ficticios. La semilla es fija, así que
cada ejecución produce exactamente los mismos archivos.

Uso: python generar_datos.py <carpeta_sql_server> <carpeta_mongodb>
"""
import csv
import heapq
import json
import math
import os
import random
import sys
from datetime import date, datetime, timedelta

SEMILLA = 16713
CORTE = datetime(2026, 8, 19, 12, 0, 0)          # fecha de corte de los datos (hora de Lima)
DESFASE_UTC = timedelta(hours=5)                  # Lima = UTC-5
rnd = random.Random(SEMILLA)

# --------------------------------------------------------------------------------------
# 1. Catálogo académico
# --------------------------------------------------------------------------------------
CARRERAS = [
    (1, "ISW", "Ingeniería de Software"),
    (2, "ISI", "Ingeniería de Sistemas de Información"),
    (3, "CCO", "Ciencias de la Computación"),
]
PLANES = [  # id, id_carrera, version, fecha_vigencia
    (1, 1, "2023", date(2023, 3, 1)),
    (2, 1, "2026", date(2026, 3, 1)),
    (3, 2, "2023", date(2023, 3, 1)),
    (4, 3, "2023", date(2023, 3, 1)),
]
ETIQUETA_PLAN = {1: "ISW-2023", 2: "ISW-2026", 3: "ISI-2023", 4: "CCO-2023"}

CURSOS_BASE = [  # codigo, nombre, creditos
    ("PRG101", "Fundamentos de Programación", 4.0),
    ("PRG102", "Programación Orientada a Objetos", 4.0),
    ("PRG201", "Algoritmos y Estructuras de Datos", 4.0),
    ("PRG202", "Diseño de Patrones de Software", 4.0),
    ("PRG301", "Complejidad Algorítmica", 4.0),
    ("PRG302", "Programación Concurrente y Distribuida", 4.0),
    ("MAT101", "Matemática Básica", 4.0),
    ("MAT102", "Cálculo I", 4.0),
    ("MAT103", "Matemática Discreta", 4.0),
    ("MAT201", "Cálculo II", 4.0),
    ("MAT202", "Álgebra Lineal", 4.0),
    ("EST201", "Estadística Aplicada", 4.0),
    ("EST301", "Probabilidad e Inferencia", 4.0),
    ("COM101", "Comprensión y Producción de Lenguaje", 3.0),
    ("COM102", "Redacción Académica", 3.0),
    ("HUM101", "Ética y Ciudadanía", 3.0),
    ("HUM201", "Seminario de Investigación Académica", 3.0),
    ("ING101", "Introducción a la Ingeniería", 3.0),
    ("CCO101", "Introducción a la Computación", 3.0),
    ("FIS101", "Física para Computación", 4.0),
    ("ADM101", "Fundamentos de Gestión Empresarial", 3.0),
    ("BDD201", "Diseño de Base de Datos", 4.0),
    ("BDD301", "Administración de Base de Datos", 4.0),
    ("BDD302", "Bases de Datos No Relacionales", 3.0),
    ("SWE201", "Ingeniería de Requisitos", 4.0),
    ("SWE202", "Interacción Humano-Computador", 3.5),
    ("SWE301", "Arquitectura de Software", 4.0),
    ("SWE302", "Aseguramiento de Calidad de Software", 4.0),
    ("SWE303", "Desarrollo de Aplicaciones Web", 4.0),
    ("SWE304", "Desarrollo de Aplicaciones Móviles", 4.0),
    ("SIS201", "Procesos de Negocio", 4.0),
    ("SIS202", "Sistemas de Información Empresarial", 4.0),
    ("SIS301", "Arquitectura Empresarial", 4.0),
    ("SIS302", "Inteligencia de Negocios", 4.0),
    ("SIS303", "Gestión de Proyectos de TI", 3.0),
    ("SIS304", "Gobierno y Auditoría de TI", 3.0),
    ("SIS305", "Transformación Digital", 3.0),
    ("SIS306", "Analítica de Datos", 4.0),
    ("ARQ201", "Arquitectura de Computadoras", 4.0),
    ("SOP301", "Sistemas Operativos", 4.0),
    ("RED301", "Redes y Comunicaciones", 4.0),
    ("SEG301", "Seguridad de la Información", 3.0),
    ("CCO201", "Teoría de la Computación", 4.0),
    ("CCO301", "Inteligencia Artificial", 4.0),
    ("CCO302", "Aprendizaje Automático", 4.0),
    ("CCO303", "Computación Gráfica", 4.0),
    ("CCO304", "Compiladores", 4.0),
]

# Malla de cada plan: lista de ciclos; cada elemento es (codigo, [prerrequisitos], es_obligatorio)
MALLAS = {
    1: [  # Ingeniería de Software, versión 2023
        [("PRG101", [], 1), ("MAT101", [], 1), ("COM101", [], 1), ("ING101", [], 1), ("HUM101", [], 1)],
        [("PRG102", ["PRG101"], 1), ("MAT102", ["MAT101"], 1), ("MAT103", ["MAT101"], 1),
         ("COM102", ["COM101"], 1), ("FIS101", ["MAT101"], 1)],
        [("PRG201", ["PRG102", "MAT103"], 1), ("BDD201", ["PRG102"], 1), ("SWE201", ["PRG102"], 1),
         ("EST201", ["MAT102"], 1), ("ARQ201", ["FIS101"], 1)],
        [("PRG202", ["PRG201"], 1), ("SWE303", ["PRG201", "BDD201"], 1), ("SWE202", ["SWE201"], 1),
         ("BDD301", ["BDD201"], 1), ("SOP301", ["ARQ201"], 1)],
        [("SWE301", ["PRG202"], 1), ("SWE302", ["SWE201"], 1), ("RED301", ["ARQ201"], 1),
         ("PRG301", ["PRG201"], 1), ("HUM201", ["COM102"], 1)],
        [("SWE304", ["SWE303"], 0), ("SEG301", ["RED301"], 1), ("BDD302", ["BDD301"], 0),
         ("CCO301", ["PRG201", "EST201"], 0), ("ADM101", [], 1)],
    ],
    2: [  # Ingeniería de Software, versión 2026 (adelanta base de datos y vuelve obligatoria BDD302)
        [("PRG101", [], 1), ("MAT101", [], 1), ("COM101", [], 1), ("ING101", [], 1), ("HUM101", [], 1)],
        [("PRG102", ["PRG101"], 1), ("MAT102", ["MAT101"], 1), ("MAT103", ["MAT101"], 1),
         ("BDD201", ["PRG101"], 1), ("COM102", ["COM101"], 1)],
        [("PRG201", ["PRG102", "MAT103"], 1), ("SWE201", ["PRG102"], 1), ("EST201", ["MAT102"], 1),
         ("FIS101", ["MAT101"], 1), ("BDD302", ["BDD201"], 1)],
        [("PRG202", ["PRG201"], 1), ("SWE303", ["PRG201", "BDD201"], 1), ("SWE202", ["SWE201"], 1),
         ("BDD301", ["BDD201"], 1), ("ARQ201", ["FIS101"], 1)],
        [("SWE301", ["PRG202"], 1), ("SWE302", ["SWE201"], 1), ("SOP301", ["ARQ201"], 1),
         ("CCO301", ["PRG201", "EST201"], 0), ("HUM201", ["COM102"], 1)],
        [("SWE304", ["SWE303"], 1), ("RED301", ["ARQ201"], 1), ("PRG301", ["PRG201"], 0),
         ("SEG301", ["SOP301"], 1), ("ADM101", [], 1)],
    ],
    3: [  # Ingeniería de Sistemas de Información, versión 2023
        [("PRG101", [], 1), ("MAT101", [], 1), ("COM101", [], 1), ("ING101", [], 1), ("ADM101", [], 1)],
        [("PRG102", ["PRG101"], 1), ("MAT102", ["MAT101"], 1), ("COM102", ["COM101"], 1),
         ("SIS202", ["ING101"], 1), ("HUM101", [], 1)],
        [("BDD201", ["PRG102"], 1), ("EST201", ["MAT102"], 1), ("SIS201", ["ADM101"], 1),
         ("SWE201", ["PRG102"], 1), ("MAT103", ["MAT101"], 1)],
        [("BDD301", ["BDD201"], 1), ("SIS301", ["SIS201"], 1), ("SIS303", ["SIS202"], 1),
         ("SWE202", ["SWE201"], 0), ("PRG201", ["PRG102", "MAT103"], 1)],
        [("SIS302", ["BDD201", "EST201"], 1), ("SWE303", ["PRG201", "BDD201"], 1), ("SIS304", ["SIS301"], 1),
         ("HUM201", ["COM102"], 1), ("BDD302", ["BDD201"], 0)],
        [("SWE302", ["SWE201"], 1), ("SEG301", ["SIS304"], 1), ("SWE304", ["SWE303"], 0),
         ("SIS305", ["SIS301"], 1), ("SIS306", ["SIS302"], 1)],
    ],
    4: [  # Ciencias de la Computación, versión 2023
        [("PRG101", [], 1), ("MAT101", [], 1), ("COM101", [], 1), ("CCO101", [], 1), ("HUM101", [], 1)],
        [("PRG102", ["PRG101"], 1), ("MAT102", ["MAT101"], 1), ("MAT103", ["MAT101"], 1),
         ("COM102", ["COM101"], 1), ("FIS101", ["MAT101"], 1)],
        [("PRG201", ["PRG102", "MAT103"], 1), ("MAT201", ["MAT102"], 1), ("MAT202", ["MAT102"], 1),
         ("ARQ201", ["FIS101"], 1), ("CCO201", ["MAT103"], 1)],
        [("PRG301", ["PRG201"], 1), ("EST201", ["MAT102"], 1), ("BDD201", ["PRG102"], 1),
         ("SOP301", ["ARQ201"], 1), ("CCO303", ["MAT202", "PRG201"], 0)],
        [("CCO301", ["PRG201", "EST201"], 1), ("CCO304", ["CCO201", "PRG201"], 1), ("RED301", ["ARQ201"], 1),
         ("EST301", ["EST201"], 1), ("HUM201", ["COM102"], 1)],
        [("CCO302", ["CCO301", "MAT202"], 1), ("PRG302", ["PRG301", "SOP301"], 1), ("SEG301", ["RED301"], 1),
         ("BDD302", ["BDD201"], 0), ("ADM101", [], 1)],
    ],
}

PERIODOS = [
    # id, codigo, inicio_clases, fin_clases, inicio_matricula, fin_matricula, inicio_cambio, fin_cambio, limite
    (1, "2025-20", date(2025, 8, 18), date(2025, 12, 6), datetime(2025, 8, 4, 8), datetime(2025, 8, 23),
     datetime(2025, 8, 18, 8), datetime(2025, 8, 30), 21.0),
    (2, "2026-10", date(2026, 3, 23), date(2026, 7, 11), datetime(2026, 3, 9, 8), datetime(2026, 3, 28),
     datetime(2026, 3, 23, 8), datetime(2026, 4, 4), 22.0),
    (3, "2026-20", date(2026, 8, 17), date(2026, 12, 5), datetime(2026, 8, 3, 8), datetime(2026, 8, 22),
     datetime(2026, 8, 17, 8), datetime(2026, 8, 29), 22.0),
]
FECHAS_ACTA_PREVIAS = [date(2022, 12, 17), date(2023, 7, 15), date(2023, 12, 16),
                       date(2024, 7, 13), date(2024, 12, 14), date(2025, 7, 12)]
CODIGOS_PREVIOS = ["2022-20", "2023-10", "2023-20", "2024-10", "2024-20", "2025-10"]
FECHA_ACTA = {1: date(2025, 12, 13), 2: date(2026, 7, 18)}

NOMBRES = ["Adriana", "Alejandro", "Álvaro", "Ana Lucía", "Andrea", "Ángel", "Antonella", "Bruno", "Camila",
           "Carlos", "Carolina", "César", "Claudia", "Cristina", "Daniela", "David", "Diana", "Diego", "Eduardo",
           "Elena", "Emilia", "Enrique", "Esteban", "Fabiola", "Fernando", "Fiorella", "Gabriel", "Gabriela",
           "Gonzalo", "Guillermo", "Héctor", "Ignacio", "Isabel", "Iván", "Javier", "Jimena", "Joaquín", "Jorge",
           "José Luis", "Juan Pablo", "Karina", "Laura", "Leonardo", "Lorena", "Lucía", "Luis Miguel", "Marcela",
           "Marco", "María José", "Mariana", "Martín", "Mateo", "Mauricio", "Melissa", "Miguel", "Milagros",
           "Natalia", "Nicolás", "Óscar", "Paola", "Patricia", "Paula", "Pedro", "Rafael", "Raúl", "Renato",
           "Rocío", "Rodrigo", "Rosa", "Samuel", "Sandra", "Santiago", "Sebastián", "Silvia", "Sofía", "Susana",
           "Tatiana", "Tomás", "Valentina", "Valeria", "Verónica", "Vicente", "Ximena", "Yolanda"]
APELLIDOS = ["Aguilar", "Alvarado", "Aranda", "Arce", "Benavides", "Bravo", "Cabrera", "Calderón", "Campos",
             "Cárdenas", "Carrasco", "Castañeda", "Castillo", "Cáceres", "Chávez", "Contreras", "Cornejo", "Cortez",
             "Cruz", "Delgado", "Díaz", "Domínguez", "Escobar", "Espinoza", "Fernández", "Figueroa", "Fuentes",
             "Gallardo", "García", "Gómez", "Guerrero", "Gutiérrez", "Herrera", "Huamán", "Ibáñez", "Lazo", "León",
             "Linares", "López", "Luna", "Maldonado", "Mamani", "Marín", "Medina", "Mejía", "Mendoza", "Miranda",
             "Molina", "Montoya", "Morales", "Navarro", "Núñez", "Ochoa", "Ortega", "Ortiz", "Pacheco", "Palacios",
             "Paredes", "Peña", "Pérez", "Pinedo", "Ponce", "Quispe", "Ramírez", "Ramos", "Reyes", "Ríos", "Rivas",
             "Rivera", "Rojas", "Romero", "Rosales", "Ruiz", "Salas", "Salinas", "Sánchez", "Sandoval", "Soto",
             "Suárez", "Tapia", "Tello", "Trujillo", "Valdivia", "Valencia", "Vargas", "Vásquez", "Vega", "Vera",
             "Vidal", "Villanueva", "Zamora", "Zapata", "Zegarra"]


def nombre_persona():
    return rnd.choice(NOMBRES), f"{rnd.choice(APELLIDOS)} {rnd.choice(APELLIDOS)}"


# --------------------------------------------------------------------------------------
# 2. Tablas en memoria (listas de tuplas en el orden físico de las columnas)
# --------------------------------------------------------------------------------------
T = {nombre: [] for nombre in [
    "carrera", "plan_estudio", "curso", "curso_plan", "prerrequisito", "estudiante", "antecedente_academico",
    "periodo_academico", "gestor_matricula", "seccion", "bloque_horario", "docente", "asignacion_docente",
    "matricula", "detalle_matricula", "inscripcion_seccion", "solicitud_cambio"]}
COLUMNAS = {
    "carrera": ["id_carrera", "codigo", "nombre"],
    "plan_estudio": ["id_plan_estudio", "id_carrera", "version", "fecha_vigencia"],
    "curso": ["id_curso", "codigo", "nombre", "creditos"],
    "curso_plan": ["id_curso_plan", "id_plan_estudio", "id_curso", "ciclo_sugerido", "es_obligatorio"],
    "prerrequisito": ["id_prerrequisito", "id_curso_plan_objetivo", "id_curso_plan_requerido"],
    "estudiante": ["id_estudiante", "codigo", "nombres", "apellidos", "correo"],
    "antecedente_academico": ["id_antecedente_academico", "id_estudiante", "id_curso", "fecha_aprobacion",
                              "referencia_validacion"],
    "periodo_academico": ["id_periodo_academico", "codigo", "fecha_inicio_clases", "fecha_fin_clases",
                          "inicio_matricula", "fin_matricula", "inicio_cambio", "fin_cambio", "limite_creditos"],
    "gestor_matricula": ["id_gestor_matricula", "codigo", "nombres", "apellidos"],
    "seccion": ["id_seccion", "id_curso", "id_periodo_academico", "codigo", "capacidad", "tipo_dictado", "estado",
                "id_gestor_matricula"],
    "bloque_horario": ["id_bloque_horario", "id_seccion", "dia_semana", "hora_inicio", "hora_fin"],
    "docente": ["id_docente", "codigo", "nombres", "apellidos"],
    "asignacion_docente": ["id_asignacion_docente", "id_docente", "id_seccion"],
    "matricula": ["id_matricula", "id_estudiante", "id_periodo_academico", "id_plan_estudio", "fecha_registro"],
    "detalle_matricula": ["id_detalle_matricula", "id_matricula", "id_curso", "fecha_registro"],
    "inscripcion_seccion": ["id_inscripcion_seccion", "id_detalle_matricula", "id_seccion", "id_solicitud_cambio",
                            "fecha_inicio", "fecha_fin"],
    "solicitud_cambio": ["id_solicitud_cambio", "id_inscripcion_seccion_origen", "id_seccion_destino",
                         "fecha_solicitud", "motivo", "estado", "fecha_resolucion", "motivo_resolucion",
                         "id_gestor_matricula"],
}

# --- catálogo ---
for c in CARRERAS:
    T["carrera"].append(c)
for p in PLANES:
    T["plan_estudio"].append(p)
ID_CURSO = {}
CURSO = {}
for i, (cod, nom, cre) in enumerate(CURSOS_BASE, start=1):
    T["curso"].append((i, cod, nom, cre))
    ID_CURSO[cod] = i
    CURSO[i] = {"codigo": cod, "nombre": nom, "creditos": cre}

ID_CURSO_PLAN = {}          # (plan, codigo) -> id_curso_plan
CICLO = {}                  # (plan, id_curso) -> ciclo
PRERREQ = {}                # (plan, id_curso) -> [id_curso requeridos]
CURSOS_PLAN = {}            # plan -> [id_curso]
OBLIG = {}
n = 0
for plan, ciclos in MALLAS.items():
    CURSOS_PLAN[plan] = []
    for num_ciclo, cursos in enumerate(ciclos, start=1):
        for cod, pre, oblig in cursos:
            n += 1
            T["curso_plan"].append((n, plan, ID_CURSO[cod], num_ciclo, oblig))
            ID_CURSO_PLAN[(plan, cod)] = n
            CICLO[(plan, ID_CURSO[cod])] = num_ciclo
            PRERREQ[(plan, ID_CURSO[cod])] = [ID_CURSO[x] for x in pre]
            OBLIG[(plan, ID_CURSO[cod])] = oblig
            CURSOS_PLAN[plan].append(ID_CURSO[cod])
n = 0
for plan, ciclos in MALLAS.items():
    for num_ciclo, cursos in enumerate(ciclos, start=1):
        for cod, pre, _ in cursos:
            for req in pre:
                assert CICLO[(plan, ID_CURSO[req])] < num_ciclo, (plan, cod, req)
                n += 1
                T["prerrequisito"].append((n, ID_CURSO_PLAN[(plan, cod)], ID_CURSO_PLAN[(plan, req)]))

for p in PERIODOS:
    T["periodo_academico"].append(p)
PERIODO = {p[0]: dict(codigo=p[1], inicio_clases=p[2], fin_clases=p[3], ini_mat=p[4], fin_mat=p[5],
                      ini_cam=p[6], fin_cam=p[7], limite=p[8]) for p in PERIODOS}

# --- gestores y docentes ---
usados = set()


def persona_unica():
    while True:
        nom, ape = nombre_persona()
        if (nom, ape) not in usados and ape.split()[0] != ape.split()[1]:
            usados.add((nom, ape))
            return nom, ape


AREAS = ["PRG", "MAT", "EST", "COM", "HUM", "ING", "CCO", "FIS", "ADM", "BDD", "SWE", "SIS", "ARQ", "SOP", "RED",
         "SEG"]
GESTOR_AREA = {}
for i in range(1, 9):
    nom, ape = persona_unica()
    T["gestor_matricula"].append((i, f"G{i:03d}", nom, ape))
for k, area in enumerate(AREAS):
    GESTOR_AREA[area] = (k % 8) + 1
GESTOR = {g[0]: g for g in T["gestor_matricula"]}

DOCENTES_AREA = {a: [] for a in AREAS}
DOCENTES_POR_AREA = {"PRG": 16, "MAT": 16, "EST": 6, "COM": 9, "HUM": 7, "ING": 4, "CCO": 8, "FIS": 6, "ADM": 5,
                     "BDD": 8, "SWE": 10, "SIS": 8, "ARQ": 5, "SOP": 4, "RED": 4, "SEG": 4}
N_DOCENTES = sum(DOCENTES_POR_AREA.values())
i = 0
for area in AREAS:
    for _ in range(DOCENTES_POR_AREA[area]):
        i += 1
        nom, ape = persona_unica()
        T["docente"].append((i, f"D{i:04d}", nom, ape))
        DOCENTES_AREA[area].append(i)
DOCENTE = {d[0]: d for d in T["docente"]}
agenda_docente = {}          # (periodo, id_docente) -> [(dia, ini, fin)]
carga_docente = {}           # (periodo, id_docente) -> secciones asignadas
MAX_SECCIONES_DOCENTE = 5


def se_cruzan(bloques_a, bloques_b):
    for (d1, i1, f1) in bloques_a:
        for (d2, i2, f2) in bloques_b:
            if d1 == d2 and i1 < f2 and i2 < f1:
                return (d1, i1, f1, d2, i2, f2)
    return None


# --------------------------------------------------------------------------------------
# 3. Estudiantes y antecedentes previos al horizonte simulado
# --------------------------------------------------------------------------------------
class Estudiante:
    __slots__ = ("id", "codigo", "nombres", "apellidos", "plan", "ingreso", "turno", "aprobados", "activo")


ESTUDIANTES = []
antecedente_id = 0
contador_ingreso = {}


def nuevo_estudiante(plan, anio_ingreso, periodo_ingreso):
    e = Estudiante()
    e.id = len(ESTUDIANTES) + 1
    contador_ingreso[anio_ingreso] = contador_ingreso.get(anio_ingreso, 0) + 1
    e.codigo = f"E{anio_ingreso}{contador_ingreso[anio_ingreso]:04d}"
    e.nombres, e.apellidos = nombre_persona()
    e.plan = plan
    e.ingreso = periodo_ingreso            # 0 = anterior al horizonte; 1..3 = periodo simulado
    e.turno = rnd.choices(["M", "T", "N"], weights=[40, 30, 30])[0]
    e.aprobados = {}                       # id_curso -> fecha_aprobacion
    e.activo = True
    ESTUDIANTES.append(e)
    T["estudiante"].append((e.id, e.codigo, e.nombres, e.apellidos,
                            f"{e.codigo.lower()}@estudiantes.matriculaclara.example"))
    return e


def plan_aleatorio(periodo_ingreso):
    carrera = rnd.choices([1, 2, 3], weights=[45, 30, 25])[0]
    if carrera == 1:
        return 2 if periodo_ingreso >= 2 else 1
    return 3 if carrera == 2 else 4


def registrar_antecedente(e, id_curso, fecha, codigo_periodo):
    global antecedente_id
    antecedente_id += 1
    e.aprobados[id_curso] = fecha
    T["antecedente_academico"].append(
        (antecedente_id, e.id, id_curso, fecha,
         f"ACTA-{codigo_periodo}-{CURSO[id_curso]['codigo']}-{antecedente_id:05d}"))


# 900 estudiantes que ya venían estudiando (niveles 2 a 6 al iniciar 2025-20)
for _ in range(900):
    nivel = rnd.choices([2, 3, 4, 5, 6], weights=[26, 24, 20, 17, 13])[0]
    anio = {2: 2025, 3: 2024, 4: 2024, 5: 2023, 6: 2023}[nivel]
    e = nuevo_estudiante(plan_aleatorio(0), anio, 0)
    ciclos = MALLAS[e.plan]
    omitido = None
    if rnd.random() < 0.12:               # dejó pendiente un curso de su último ciclo cursado
        omitido = rnd.choice(ciclos[nivel - 2])[0]
    for c in range(1, nivel):             # ciclos 1 .. nivel-1 ya cursados
        indice_fecha = len(FECHAS_ACTA_PREVIAS) - (nivel - 1) + (c - 1)
        for cod, _, _ in ciclos[c - 1]:
            if cod == omitido:
                continue
            registrar_antecedente(e, ID_CURSO[cod], FECHAS_ACTA_PREVIAS[indice_fecha], CODIGOS_PREVIOS[indice_fecha])

NUEVOS = {1: 300, 2: 250, 3: 350}
ANIO_INGRESO = {1: 2025, 2: 2026, 3: 2026}

# --------------------------------------------------------------------------------------
# 4. Simulación por periodo
# --------------------------------------------------------------------------------------
MOTIVOS = [
    ("TRABAJO", "Mi horario de trabajo cambió y ya no puedo asistir a las clases de la sección actual."),
    ("TRABAJO", "Empecé prácticas preprofesionales y el turno coincide con las clases de mi sección."),
    ("TRABAJO", "Mi empleador me asignó un turno fijo que coincide con el horario de la sección actual."),
    ("TRASLADO", "El traslado desde mi distrito me impide llegar a tiempo al primer bloque de la sección actual."),
    ("TRASLADO", "Me mudé de distrito y el horario de la otra sección me permite llegar a tiempo."),
    ("SALUD", "Tengo un tratamiento médico programado en el mismo horario de la sección actual."),
    ("SALUD", "Por indicación médica debo evitar el turno de la noche durante este periodo."),
    ("FAMILIAR", "Debo cuidar a un familiar en el horario de la sección actual."),
    ("FAMILIAR", "Una responsabilidad familiar me impide asistir a las clases del día sábado."),
    ("PREFERENCIA_HORARIO", "Prefiero concentrar mis clases en el turno de la mañana."),
    ("PREFERENCIA_HORARIO", "Quiero liberar la tarde para avanzar el trabajo final de otro curso."),
    ("PREFERENCIA_HORARIO", "La otra sección me deja menos horas libres entre clases."),
    ("GRUPO_DE_ESTUDIO", "Mi grupo de trabajo está en la otra sección y coordinamos mejor en ese horario."),
    ("MODALIDAD", "Necesito una sección con menos actividades en vivo por mi disponibilidad de conexión."),
    ("MODALIDAD", "Prefiero la sección con sesiones síncronas para resolver dudas en clase."),
]
DIAS = {1: "lunes", 2: "martes", 3: "miércoles", 4: "jueves", 5: "viernes", 6: "sábado", 7: "domingo"}
INICIOS_TURNO = {"M": [7 * 60, 9 * 60, 11 * 60], "T": [13 * 60, 15 * 60, 17 * 60], "N": [19 * 60, 21 * 60]}
PARES_DIAS = [(1, 3), (2, 4), (3, 5), (1, 4), (2, 5), (1, 5), (2, 6), (4, 6)]

SECCION = {}                 # id -> dict
SECCIONES_CURSO = {}         # (periodo, id_curso) -> [id_seccion]
ocupacion = {}               # id_seccion -> vigentes
MATRICULA = {}               # (id_estudiante, periodo) -> dict
DETALLE = {}                 # id_detalle -> dict
INSCRIPCION = {}             # id_inscripcion -> dict
SOLICITUD = {}               # id_solicitud -> dict
EVENTOS = []                 # eventos de seguimiento para MongoDB
ids = {"seccion": 0, "bloque": 0, "asignacion": 0, "matricula": 0, "detalle": 0, "inscripcion": 0, "solicitud": 0}


def siguiente(nombre):
    ids[nombre] += 1
    return ids[nombre]


def hhmm(minutos):
    return f"{minutos // 60:02d}:{minutos % 60:02d}"


def elegibles(e, periodo):
    """Cursos del plan que el estudiante puede llevar al iniciar el periodo, de menor a mayor ciclo."""
    inicio = PERIODO[periodo]["inicio_clases"]
    lista = []
    for id_curso in CURSOS_PLAN[e.plan]:
        if id_curso in e.aprobados:
            continue
        if all(req in e.aprobados and e.aprobados[req] < inicio for req in PRERREQ[(e.plan, id_curso)]):
            lista.append(id_curso)
    lista.sort(key=lambda c: (CICLO[(e.plan, c)], rnd.random()))
    return lista


def plan_de_cursos(e, periodo):
    limite = PERIODO[periodo]["limite"]
    deseados = rnd.choices([3, 4, 5, 6], weights=[8, 22, 50, 20])[0]
    elegidos, creditos = [], 0.0
    for id_curso in elegibles(e, periodo):
        if len(elegidos) >= deseados:
            break
        if creditos + CURSO[id_curso]["creditos"] <= limite:
            elegidos.append(id_curso)
            creditos += CURSO[id_curso]["creditos"]
    return elegidos


def crear_secciones(periodo, demanda):
    for id_curso in sorted(demanda):
        d = demanda[id_curso]
        n_sec = max(1, math.ceil(d / 31))
        capacidades = [rnd.choice([26, 28, 30, 32, 34, 36]) for _ in range(n_sec)]
        if n_sec == 1:
            capacidades = [max(12, min(40, d + rnd.choice([-2, 0, 2, 4])))]
        holgura = rnd.uniform(1.02, 1.30)                      # unos cursos quedan ajustados y otros con margen
        objetivo_min, objetivo_max = math.ceil(d * holgura), math.ceil(d * (holgura + 0.06))
        guard = 0
        while sum(capacidades) < objetivo_min and guard < 500:
            capacidades[rnd.randrange(n_sec)] += 1
            guard += 1
        while sum(capacidades) > objetivo_max and guard < 1000:
            k = rnd.randrange(n_sec)
            if capacidades[k] > 12:
                capacidades[k] -= 1
            guard += 1
        area = CURSO[id_curso]["codigo"][:3]
        contador_turno = {"M": 0, "T": 0, "N": 0, "V": 0}
        turnos = ["M", "T", "N"]
        rnd.shuffle(turnos)
        for k, cap in enumerate(capacidades):
            tipo = rnd.choices(["SINCRONA", "MIXTA", "ASINCRONA"], weights=[70, 20, 10])[0]
            if n_sec == 1 and tipo == "ASINCRONA":
                tipo = "SINCRONA"
            turno = turnos[k % 3]
            bloques = []
            if tipo == "SINCRONA":
                dias = rnd.choice(PARES_DIAS)
                if turno == "N" and rnd.random() < 0.35:
                    ini = rnd.choice([18 * 60, 20 * 60])      # rejilla nocturna alterna
                else:
                    ini = rnd.choice(INICIOS_TURNO[turno])
                bloques = [(dias[0], ini, ini + 120), (dias[1], ini, ini + 120)]
            elif tipo == "MIXTA":
                dia = rnd.randint(1, 6)
                if rnd.random() < 0.4:
                    ini = {"M": 8 * 60, "T": 14 * 60, "N": 18 * 60}[turno]
                    bloques = [(dia, ini, ini + 180)]         # bloque de tres horas
                else:
                    ini = rnd.choice(INICIOS_TURNO[turno])
                    bloques = [(dia, ini, ini + 120)]
            letra = "V" if tipo == "ASINCRONA" else turno
            contador_turno[letra] += 1
            id_sec = siguiente("seccion")
            # docentes del área, sin cruce propio y con carga razonable; si el área se satura, cualquier docente libre
            n_doc = 2 if rnd.random() < 0.10 else 1
            asignados = []
            del_area = DOCENTES_AREA[area][:]
            rnd.shuffle(del_area)
            otros = [x for x in rnd.sample(range(1, N_DOCENTES + 1), N_DOCENTES) if x not in del_area]
            for tope in (MAX_SECCIONES_DOCENTE, 99):
                for id_doc in del_area + otros:
                    if len(asignados) == n_doc:
                        break
                    if id_doc in asignados or carga_docente.get((periodo, id_doc), 0) >= tope:
                        continue
                    agenda = agenda_docente.setdefault((periodo, id_doc), [])
                    if not se_cruzan(agenda, bloques):
                        asignados.append(id_doc)
                        agenda.extend(bloques)
                        carga_docente[(periodo, id_doc)] = carga_docente.get((periodo, id_doc), 0) + 1
                if asignados:
                    break
            SECCION[id_sec] = dict(id=id_sec, curso=id_curso, periodo=periodo, codigo=f"{letra}{contador_turno[letra]:02d}",
                                   capacidad=cap, tipo=tipo, estado="ABIERTA", gestor=GESTOR_AREA[area],
                                   bloques=bloques, docentes=asignados, turno=letra)
            SECCIONES_CURSO.setdefault((periodo, id_curso), []).append(id_sec)
            ocupacion[id_sec] = 0


def horario_vigente(mat, excluir_detalle=None):
    bloques = []
    for id_det in mat["detalles"]:
        if id_det == excluir_detalle:
            continue
        sec = SECCION[INSCRIPCION[DETALLE[id_det]["vigente"]]["seccion"]]
        bloques.extend((b[0], b[1], b[2], sec["curso"], sec["codigo"]) for b in sec["bloques"])
    return bloques


def cruce_con(mat, id_seccion, excluir_detalle=None):
    nuevos = SECCION[id_seccion]["bloques"]
    for (d1, i1, f1, curso, codigo_seccion) in sorted(horario_vigente(mat, excluir_detalle)):
        for (d2, i2, f2) in nuevos:
            if d1 == d2 and i1 < f2 and i2 < f1:
                return (curso, d1, i1, f1, codigo_seccion)
    return None


def registrar_evento(id_sol, fecha, tipo, rol, codigo_actor, detalle, **extra):
    ev = dict(id_solicitud_cambio=id_sol, fecha=fecha, tipo=tipo, actor=dict(rol=rol, codigo=codigo_actor),
              detalle=detalle)
    ev.update(extra)
    EVENTOS.append(ev)


def matricular(e, periodo, t, cursos):
    """Evento de matrícula: intenta cada curso en una sección con vacante y sin cruce."""
    clave = (e.id, periodo)
    mat = MATRICULA.get(clave)
    creados = []
    segundos = 0
    for id_curso in cursos:
        if mat and any(DETALLE[d]["curso"] == id_curso for d in mat["detalles"]):
            continue
        creditos = sum(CURSO[DETALLE[d]["curso"]]["creditos"] for d in mat["detalles"]) if mat else 0.0
        if creditos + CURSO[id_curso]["creditos"] > PERIODO[periodo]["limite"]:
            continue
        candidatas = []
        for id_sec in SECCIONES_CURSO.get((periodo, id_curso), []):
            s = SECCION[id_sec]
            if s["estado"] != "ABIERTA" or ocupacion[id_sec] >= s["capacidad"]:
                continue
            if mat and cruce_con(mat, id_sec):
                continue
            peso = 5.0 if s["turno"] == e.turno else (2.0 if s["turno"] == "V" else 1.0)
            candidatas.append((id_sec, peso))
        if not candidatas:
            continue
        id_sec = rnd.choices([c[0] for c in candidatas], weights=[c[1] for c in candidatas])[0]
        if mat is None:
            mat = dict(id=siguiente("matricula"), estudiante=e.id, periodo=periodo, plan=e.plan, fecha=t, detalles=[])
            MATRICULA[clave] = mat
        momento = t + timedelta(seconds=segundos)
        segundos += rnd.randint(20, 90)
        id_det = siguiente("detalle")
        id_ins = siguiente("inscripcion")
        DETALLE[id_det] = dict(id=id_det, matricula=mat["id"], curso=id_curso, fecha=momento, vigente=id_ins,
                               estudiante=e.id, periodo=periodo)
        INSCRIPCION[id_ins] = dict(id=id_ins, detalle=id_det, seccion=id_sec, solicitud=None, inicio=momento, fin=None)
        mat["detalles"].append(id_det)
        ocupacion[id_sec] += 1
        creados.append(id_det)
    return creados


def simular_periodo(periodo):
    P = PERIODO[periodo]
    limite_tiempo = CORTE if periodo == 3 else datetime.max
    # altas de estudiantes nuevos
    for _ in range(NUEVOS[periodo]):
        nuevo_estudiante(plan_aleatorio(periodo), ANIO_INGRESO[periodo], periodo)
    # intención de matrícula y demanda
    intencion = {}
    demanda = {}
    for e in ESTUDIANTES:
        if not e.activo:
            continue
        if e.ingreso != periodo and rnd.random() > 0.94:      # no se matricula este periodo
            continue
        cursos = plan_de_cursos(e, periodo)
        if not cursos:
            e.activo = False                                   # completó su plan
            continue
        intencion[e.id] = cursos
        for c in cursos:
            demanda[c] = demanda.get(c, 0) + 1
    crear_secciones(periodo, demanda)

    cola = []                                                  # (momento, orden, tipo, datos)
    orden = 0

    def programar(momento, tipo, datos):
        nonlocal orden
        orden += 1
        heapq.heappush(cola, (momento, orden, tipo, datos))

    fin_mat = P["fin_mat"] - timedelta(seconds=1)
    for id_est, cursos in intencion.items():
        # la mayoría se matricula en los primeros días de la ventana
        dias = rnd.choices(range(0, 19), weights=[26, 18, 12, 8, 6, 4, 3, 3, 2, 2, 2, 2, 2, 2, 2, 2, 2, 1, 1])[0]
        t = P["ini_mat"].replace(hour=0, minute=0) + timedelta(days=dias, hours=rnd.randint(8, 22),
                                                                minutes=rnd.randint(0, 59),
                                                                seconds=rnd.randint(0, 59))
        t = max(P["ini_mat"] + timedelta(seconds=rnd.randint(1, 3000)), min(t, fin_mat))
        if rnd.random() < 0.10 and len(cursos) >= 4:           # deja un curso para agregarlo después
            programar(t, "MATRICULA", (id_est, cursos[:-1]))
            t2 = min(t + timedelta(days=rnd.randint(1, 4), hours=rnd.randint(1, 9)), fin_mat)
            programar(t2, "MATRICULA", (id_est, cursos[-1:]))
        else:
            programar(t, "MATRICULA", (id_est, cursos))

    est_por_id = {e.id: e for e in ESTUDIANTES}
    fin_cam = P["fin_cam"] - timedelta(seconds=1)

    def horario_laboral(t):
        """Docentes y gestores intervienen entre las 08:00 y las 20:00; fuera de ese rango pasa al siguiente turno."""
        if t.hour < 8:
            t = t.replace(hour=8 + t.hour % 3)
        elif t.hour >= 20:
            t = (t + timedelta(days=1)).replace(hour=8 + t.hour % 3)
        if t > fin_cam:                                         # último día del plazo: se atiende por la tarde
            t = fin_cam.replace(hour=16 + t.hour % 3, minute=t.minute, second=t.second)
        return t

    def tal_vez_solicitar(id_det, desde, prob):
        if rnd.random() >= prob:
            return
        base = max(desde + timedelta(hours=1), P["ini_cam"] + timedelta(minutes=rnd.randint(5, 600)))
        t = base + timedelta(hours=rnd.randint(0, 150), minutes=rnd.randint(0, 59), seconds=rnd.randint(0, 59))
        if t <= fin_cam - timedelta(hours=30):                  # deja margen para que alcance a resolverse
            programar(t, "SOLICITUD", id_det)

    while cola:
        momento, _, tipo, datos = heapq.heappop(cola)
        if momento > limite_tiempo:
            continue                                            # posterior a la fecha de corte
        if tipo == "MATRICULA":
            id_est, cursos = datos
            for id_det in matricular(est_por_id[id_est], periodo, momento, cursos):
                tal_vez_solicitar(id_det, momento, 0.065)
        elif tipo == "SOLICITUD":
            id_det = datos
            det = DETALLE[id_det]
            origen = INSCRIPCION[det["vigente"]]
            if any(s["origen"] == origen["id"] and s["estado"] == "PENDIENTE" for s in det.get("solicitudes", [])):
                continue
            otras = [s for s in SECCIONES_CURSO[(periodo, det["curso"])]
                     if s != origen["seccion"] and SECCION[s]["estado"] == "ABIERTA"]
            if not otras:
                continue
            e = est_por_id[det["estudiante"]]
            mat = MATRICULA[(e.id, periodo)]
            # casi siempre pide una sección compatible; a veces no revisa cupo ni horario
            compatibles = [s for s in otras if ocupacion[s] < SECCION[s]["capacidad"]
                           and not cruce_con(mat, s, excluir_detalle=id_det)]
            destino = rnd.choice(compatibles) if compatibles and rnd.random() < 0.72 else rnd.choice(otras)
            categoria, texto = rnd.choice(MOTIVOS)
            id_sol = siguiente("solicitud")
            sol = dict(id=id_sol, origen=origen["id"], destino=destino, fecha=momento, motivo=texto,
                       categoria=categoria, estado="PENDIENTE", resolucion=None, motivo_resolucion=None,
                       gestor=None, detalle=id_det, periodo=periodo, estudiante=e.id)
            SOLICITUD[id_sol] = sol
            det.setdefault("solicitudes", []).append(sol)
            adjuntos = None
            if categoria in ("TRABAJO", "SALUD") and rnd.random() < 0.6:
                nombre = "constancia_laboral.pdf" if categoria == "TRABAJO" else "constancia_medica.pdf"
                adjuntos = [dict(nombre=nombre, tipo="application/pdf", tamano_kb=rnd.randint(90, 480))]
            extra = dict(canal="PORTAL")
            if adjuntos:
                extra["adjuntos"] = adjuntos
            registrar_evento(id_sol, momento, "REGISTRO", "ESTUDIANTE", e.codigo,
                             "El estudiante registró la solicitud de cambio de sección.", **extra)
            registrar_evento(id_sol, momento + timedelta(seconds=rnd.randint(5, 40)), "NOTIFICACION", "SISTEMA",
                             "SISTEMA", "Se envió al estudiante la constancia de registro de la solicitud.",
                             canal="CORREO")
            if rnd.random() < 0.09:
                t = momento + timedelta(hours=rnd.randint(1, 20), minutes=rnd.randint(0, 59))
                programar(min(t, fin_cam), "CANCELACION", id_sol)
            else:
                if rnd.random() < 0.45:                         # el docente de origen aporta información
                    t_ap = momento + timedelta(hours=rnd.randint(1, 10), minutes=rnd.randint(0, 59))
                    programar(horario_laboral(t_ap), "APORTE", id_sol)
                t = momento + timedelta(hours=rnd.randint(11, 60), minutes=rnd.randint(0, 59),
                                        seconds=rnd.randint(0, 59))
                programar(horario_laboral(t), "RESOLUCION", id_sol)
        elif tipo == "APORTE":
            sol = SOLICITUD[datos]
            if sol["estado"] != "PENDIENTE":
                continue
            sec_origen = SECCION[INSCRIPCION[sol["origen"]]["seccion"]]
            if not sec_origen["docentes"]:
                continue
            id_doc = sec_origen["docentes"][0]
            observacion = rnd.choice([
                "No hay evaluaciones programadas en la sección de origen durante la semana del cambio.",
                "La sección de destino desarrolla los mismos temas en la semana indicada.",
                "El estudiante puede recuperar la actividad en vivo pendiente con el material del aula.",
                "La sección de origen tiene una actividad grupal en curso; conviene coordinar la entrega.",
            ])
            registrar_evento(sol["id"], momento, "APORTE_ACADEMICO", "DOCENTE", DOCENTE[id_doc][1],
                             "El docente de la sección de origen aportó información académica para la revisión.",
                             aporte=dict(docente=dict(codigo=DOCENTE[id_doc][1],
                                                      nombre_completo=f"{DOCENTE[id_doc][2]} {DOCENTE[id_doc][3]}"),
                                         observacion=observacion))
        elif tipo == "CANCELACION":
            sol = SOLICITUD[datos]
            if sol["estado"] != "PENDIENTE":
                continue
            sol.update(estado="CANCELADA", resolucion=momento)
            e = est_por_id[sol["estudiante"]]
            registrar_evento(sol["id"], momento, "CANCELACION", "ESTUDIANTE", e.codigo,
                             "El estudiante canceló la solicitud antes de su resolución.", canal="PORTAL")
        elif tipo == "RESOLUCION":
            sol = SOLICITUD[datos]
            if sol["estado"] != "PENDIENTE":
                continue
            det = DETALLE[sol["detalle"]]
            origen = INSCRIPCION[sol["origen"]]
            destino = SECCION[sol["destino"]]
            e = est_por_id[sol["estudiante"]]
            mat = MATRICULA[(e.id, periodo)]
            sec_origen = SECCION[origen["seccion"]]
            gestor = destino["gestor"] if rnd.random() < 0.8 else sec_origen["gestor"]
            impedimento = None
            if origen["fin"] is not None:
                impedimento = "La inscripción de origen ya no está vigente."
            elif destino["estado"] != "ABIERTA":
                impedimento = "La sección de destino no está abierta."
            elif ocupacion[destino["id"]] >= destino["capacidad"]:
                impedimento = "La sección de destino no tiene vacantes disponibles."
            else:
                cruce = cruce_con(mat, destino["id"], excluir_detalle=det["id"])
                if cruce:
                    curso, dia, ini, fin, codigo_seccion = cruce
                    impedimento = (f"La sección de destino se cruza con {CURSO[curso]['codigo']} {codigo_seccion} "
                                   f"({DIAS[dia]} {hhmm(ini)}-{hhmm(fin)}).")
            if impedimento is None and rnd.random() < 0.05:
                impedimento = "El motivo indicado no sustenta el cambio a criterio del gestor responsable."
            if impedimento:
                sol.update(estado="RECHAZADA", resolucion=momento, motivo_resolucion=impedimento, gestor=gestor)
                registrar_evento(sol["id"], momento, "RESOLUCION", "GESTOR", GESTOR[gestor][1],
                                 "El gestor rechazó la solicitud: " + impedimento, resultado="RECHAZADA")
            else:
                id_ins = siguiente("inscripcion")
                origen["fin"] = momento
                INSCRIPCION[id_ins] = dict(id=id_ins, detalle=det["id"], seccion=destino["id"], solicitud=sol["id"],
                                           inicio=momento, fin=None)
                det["vigente"] = id_ins
                ocupacion[origen["seccion"]] -= 1
                ocupacion[destino["id"]] += 1
                nota = rnd.choice([None, None, "Vacante disponible y horario compatible."])
                sol.update(estado="APROBADA", resolucion=momento, motivo_resolucion=nota, gestor=gestor)
                registrar_evento(sol["id"], momento, "RESOLUCION", "GESTOR", GESTOR[gestor][1],
                                 "El gestor aprobó la solicitud y se registró la nueva inscripción.",
                                 resultado="APROBADA")
                tal_vez_solicitar(det["id"], momento, 0.06)     # cadena A -> B -> C
            registrar_evento(sol["id"], momento + timedelta(seconds=rnd.randint(10, 90)), "NOTIFICACION", "SISTEMA",
                             "SISTEMA", "Se notificó al estudiante el resultado de la solicitud.",
                             canal=rnd.choice(["CORREO", "CORREO", "PORTAL"]))

    # cierre del periodo
    if periodo < 3:
        for sec in SECCION.values():
            if sec["periodo"] == periodo:
                sec["estado"] = "CERRADA"
        for det in DETALLE.values():
            if det["periodo"] == periodo and rnd.random() < 0.87:
                registrar_antecedente(est_por_id[det["estudiante"]], det["curso"], FECHA_ACTA[periodo],
                                      PERIODO[periodo]["codigo"])


for periodo in (1, 2, 3):
    simular_periodo(periodo)

# --- ajustes del periodo vigente: secciones cerradas y borradores sin publicar ---
actuales = [s for s in SECCION.values() if s["periodo"] == 3]
llenas = [s for s in actuales if ocupacion[s["id"]] >= s["capacidad"]]
for s in rnd.sample(llenas, min(6, len(llenas))):
    s["estado"] = "CERRADA"                                     # el gestor cerró secciones ya completas
cursos_actuales = sorted({s["curso"] for s in actuales})
for id_curso in rnd.sample(cursos_actuales, 9):
    area = CURSO[id_curso]["codigo"][:3]
    existentes = [SECCION[x]["codigo"] for x in SECCIONES_CURSO[(3, id_curso)]]
    k = 1
    while f"B{k:02d}" in existentes:
        k += 1
    id_sec = siguiente("seccion")
    caso = rnd.choice(["sin_docente", "sin_bloques", "completa"])
    tipo = rnd.choice(["SINCRONA", "MIXTA"])
    dia = rnd.randint(1, 6)
    ini = rnd.choice([7 * 60, 9 * 60, 15 * 60, 19 * 60])
    bloques = [] if caso == "sin_bloques" else [(dia, ini, ini + 120)]
    docentes = []
    if caso != "sin_docente":
        libres = [x for x in DOCENTES_AREA[area] if not se_cruzan(agenda_docente.get((3, x), []), bloques)]
        if libres:
            docentes = [rnd.choice(libres)]
            agenda_docente.setdefault((3, docentes[0]), []).extend(bloques)
    SECCION[id_sec] = dict(id=id_sec, curso=id_curso, periodo=3, codigo=f"B{k:02d}", capacidad=rnd.choice([24, 30, 36]),
                           tipo=tipo, estado="BORRADOR", gestor=GESTOR_AREA[area], bloques=bloques,
                           docentes=docentes, turno="B")
    SECCIONES_CURSO[(3, id_curso)].append(id_sec)
    ocupacion[id_sec] = 0

# --------------------------------------------------------------------------------------
# 5. Volcado a tablas
# --------------------------------------------------------------------------------------
for s in sorted(SECCION.values(), key=lambda x: x["id"]):
    T["seccion"].append((s["id"], s["curso"], s["periodo"], s["codigo"], s["capacidad"], s["tipo"], s["estado"],
                         s["gestor"]))
    for (dia, ini, fin) in s["bloques"]:
        T["bloque_horario"].append((siguiente("bloque"), s["id"], dia, hhmm(ini) + ":00", hhmm(fin) + ":00"))
    for id_doc in s["docentes"]:
        T["asignacion_docente"].append((siguiente("asignacion"), id_doc, s["id"]))
for m in sorted(MATRICULA.values(), key=lambda x: x["id"]):
    T["matricula"].append((m["id"], m["estudiante"], m["periodo"], m["plan"], m["fecha"]))
for d in sorted(DETALLE.values(), key=lambda x: x["id"]):
    T["detalle_matricula"].append((d["id"], d["matricula"], d["curso"], d["fecha"]))
for i in sorted(INSCRIPCION.values(), key=lambda x: x["id"]):
    T["inscripcion_seccion"].append((i["id"], i["detalle"], i["seccion"], i["solicitud"], i["inicio"], i["fin"]))
for s in sorted(SOLICITUD.values(), key=lambda x: x["id"]):
    T["solicitud_cambio"].append((s["id"], s["origen"], s["destino"], s["fecha"], s["motivo"], s["estado"],
                                  s["resolucion"], s["motivo_resolucion"], s["gestor"]))

# --------------------------------------------------------------------------------------
# 6. Comprobaciones internas antes de escribir (las mismas reglas se verifican luego en SQL)
# --------------------------------------------------------------------------------------
for s in SECCION.values():
    assert 0 <= ocupacion[s["id"]] <= s["capacidad"], ("cupo", s["id"])
    if s["estado"] == "ABIERTA":
        assert s["docentes"], ("abierta sin docente", s["id"])
        assert (not s["bloques"]) == (s["tipo"] == "ASINCRONA"), ("bloques incoherentes", s["id"])
vig = {}
for i in INSCRIPCION.values():
    if i["fin"] is None:
        vig[i["detalle"]] = vig.get(i["detalle"], 0) + 1
        assert i["fin"] is None
    else:
        assert i["inicio"] < i["fin"]
assert all(vig.get(d, 0) == 1 for d in DETALLE), "cada detalle debe tener una inscripción vigente"
for m in MATRICULA.values():
    assert m["detalles"], "matrícula vacía"
    bloques = horario_vigente(m)
    for a in range(len(bloques)):
        for b in range(a + 1, len(bloques)):
            x, y = bloques[a], bloques[b]
            assert not (x[0] == y[0] and x[1] < y[2] and y[1] < x[2]), ("cruce", m["id"])
    assert sum(CURSO[DETALLE[d]["curso"]]["creditos"] for d in m["detalles"]) <= PERIODO[m["periodo"]]["limite"]


# --------------------------------------------------------------------------------------
# 7. Escritura: SQL, CSV y JSON
# --------------------------------------------------------------------------------------
def sql_literal(v, columna):
    if v is None:
        return "NULL"
    if isinstance(v, bool):
        return "1" if v else "0"
    if isinstance(v, datetime):
        return "'" + v.strftime("%Y-%m-%dT%H:%M:%S") + "'"
    if isinstance(v, date):
        return "'" + v.strftime("%Y%m%d") + "'"
    if isinstance(v, (int, float)):
        return repr(v) if isinstance(v, float) else str(v)
    texto = str(v).replace("'", "''")
    if columna in ("nombre", "nombres", "apellidos", "correo", "referencia_validacion", "motivo",
                   "motivo_resolucion"):
        return "N'" + texto + "'"
    return "'" + texto + "'"


ORDEN_CARGA = ["carrera", "plan_estudio", "curso", "curso_plan", "prerrequisito", "estudiante",
               "antecedente_academico", "periodo_academico", "gestor_matricula", "docente", "seccion",
               "bloque_horario", "asignacion_docente", "matricula", "detalle_matricula"]


def escribir_inserts(fh, tabla, filas, lote=500):
    cols = COLUMNAS[tabla]
    for inicio in range(0, len(filas), lote):
        fh.write(f"INSERT INTO dbo.{tabla} ({', '.join(cols)}) VALUES\n")
        trozo = filas[inicio:inicio + lote]
        lineas = ["(" + ", ".join(sql_literal(v, c) for v, c in zip(fila, cols)) + ")" for fila in trozo]
        fh.write(",\n".join(lineas) + ";\n")
    fh.write("GO\n")


def main():
    dir_sql, dir_mongo = sys.argv[1], sys.argv[2]
    os.makedirs(os.path.join(dir_sql, "datos_csv"), exist_ok=True)
    os.makedirs(os.path.join(dir_mongo, "datos"), exist_ok=True)

    # 7.1 CSV
    for tabla, filas in T.items():
        with open(os.path.join(dir_sql, "datos_csv", f"{tabla}.csv"), "w", encoding="utf-8-sig", newline="") as fh:
            w = csv.writer(fh)
            w.writerow(COLUMNAS[tabla])
            for fila in filas:
                w.writerow(["" if v is None else (v.strftime("%Y-%m-%d %H:%M:%S") if isinstance(v, datetime)
                                                  else (v.isoformat() if isinstance(v, date) else v)) for v in fila])

    # 7.2 Script de carga
    conteos = {t: len(f) for t, f in T.items()}
    with open(os.path.join(dir_sql, "03_cargar_datos.sql"), "w", encoding="utf-8-sig", newline="\r\n") as fh:
        fh.write(f"""-- Matrícula Clara | TB2 | Diseño de Base de Datos (1ASI0400)
-- Script 03: carga de datos sintéticos en MatriculaClara_TB2_Dev.
-- Generado por 03_fuentes/generar_datos.py (semilla {SEMILLA}). No editar a mano: volver a generar.
-- Los nombres, códigos, correos y fechas son ficticios. Fecha de corte de los datos: {CORTE:%Y-%m-%d %H:%M} (hora de Lima).
-- Requisito: haber ejecutado 01_crear_base_y_esquema.sql y que las 17 tablas estén vacías.
-- La carga se hace antes de crear los triggers (script 05), por eso cada regla se verifica luego con el script 04.
USE MatriculaClara_TB2_Dev;
GO
SET NOCOUNT ON;
SET XACT_ABORT ON;
SET QUOTED_IDENTIFIER ON;
SET ANSI_NULLS ON;
IF EXISTS (SELECT 1 FROM dbo.carrera) OR EXISTS (SELECT 1 FROM dbo.estudiante) OR EXISTS (SELECT 1 FROM dbo.seccion)
BEGIN
    RAISERROR(N'La base ya tiene datos. Ejecutar 00_reiniciar_base_desarrollo.sql antes de volver a cargar.', 16, 1);
    SET NOEXEC ON;
END;
GO
""")
        for tabla in ORDEN_CARGA:
            fh.write(f"-- {tabla}: {conteos[tabla]} filas\n")
            escribir_inserts(fh, tabla, T[tabla])
        # inscripciones y solicitudes: se intercalan por "oleadas" porque se referencian mutuamente
        fh.write("-- inscripcion_seccion y solicitud_cambio se cargan por oleadas: cada solicitud necesita su inscripción\n"
                 "-- de origen y cada inscripción posterior necesita la solicitud aprobada que la originó.\n")
        cargadas = set()
        pendientes_ins = [f for f in T["inscripcion_seccion"]]
        pendientes_sol = [f for f in T["solicitud_cambio"]]
        sol_cargadas = set()
        oleada = 0
        while pendientes_ins or pendientes_sol:
            lote_ins = [f for f in pendientes_ins if f[3] is None or f[3] in sol_cargadas]
            if lote_ins:
                fh.write(f"-- oleada {oleada}: {len(lote_ins)} inscripciones\n")
                escribir_inserts(fh, "inscripcion_seccion", lote_ins)
                cargadas.update(f[0] for f in lote_ins)
                pendientes_ins = [f for f in pendientes_ins if f[0] not in cargadas]
            lote_sol = [f for f in pendientes_sol if f[1] in cargadas]
            if lote_sol:
                fh.write(f"-- oleada {oleada}: {len(lote_sol)} solicitudes\n")
                escribir_inserts(fh, "solicitud_cambio", lote_sol)
                sol_cargadas.update(f[0] for f in lote_sol)
                pendientes_sol = [f for f in pendientes_sol if f[0] not in sol_cargadas]
            assert lote_ins or lote_sol, "referencias circulares sin resolver"
            oleada += 1
        esperado = " UNION ALL ".join(f"SELECT N'{t}', {c}" for t, c in conteos.items())
        fh.write(f"""-- Comprobación de la carga: filas esperadas contra filas reales.
DECLARE @esperado TABLE (tabla sysname, filas INT);
INSERT INTO @esperado (tabla, filas) {esperado};
SELECT e.tabla, e.filas AS filas_esperadas, p.filas AS filas_cargadas
FROM @esperado e
JOIN (SELECT t.name AS tabla, SUM(ps.row_count) AS filas
      FROM sys.tables t JOIN sys.dm_db_partition_stats ps ON ps.object_id = t.object_id AND ps.index_id IN (0, 1)
      GROUP BY t.name) p ON p.tabla = e.tabla
ORDER BY e.tabla;
IF EXISTS (SELECT 1 FROM @esperado e
           JOIN (SELECT t.name AS tabla, SUM(ps.row_count) AS filas
                 FROM sys.tables t JOIN sys.dm_db_partition_stats ps ON ps.object_id = t.object_id AND ps.index_id IN (0, 1)
                 GROUP BY t.name) p ON p.tabla = e.tabla
           WHERE p.filas <> e.filas)
    THROW 51010, N'La carga quedó incompleta: los recuentos no coinciden.', 1;
-- Tras una carga masiva se actualizan las estadísticas con lectura completa (semana 11).
UPDATE STATISTICS dbo.inscripcion_seccion WITH FULLSCAN;
UPDATE STATISTICS dbo.detalle_matricula WITH FULLSCAN;
UPDATE STATISTICS dbo.matricula WITH FULLSCAN;
UPDATE STATISTICS dbo.solicitud_cambio WITH FULLSCAN;
UPDATE STATISTICS dbo.antecedente_academico WITH FULLSCAN;
PRINT N'CARGA_COMPLETA: {sum(conteos.values())} filas en 17 tablas';
GO
SET NOEXEC OFF;
GO
""")

    # 7.3 Documentos para MongoDB (Extended JSON)
    def fecha_bson(dt):
        return {"$date": (dt + DESFASE_UTC).strftime("%Y-%m-%dT%H:%M:%SZ")}

    est = {e.id: e for e in ESTUDIANTES}
    oferta = []
    for s in sorted(actuales + [x for x in SECCION.values() if x["periodo"] == 3 and x not in actuales],
                    key=lambda x: x["id"]):
        c = CURSO[s["curso"]]
        doc = {
            "id_seccion": s["id"],
            "periodo": PERIODO[3]["codigo"],
            "curso": {"codigo": c["codigo"], "nombre": c["nombre"], "creditos": c["creditos"]},
            "codigo_seccion": s["codigo"],
            "tipo_dictado": s["tipo"],
            "estado": s["estado"],
            "capacidad": s["capacidad"],
            "vacantes_referenciales": {"valor": s["capacidad"] - ocupacion[s["id"]],
                                       "actualizado_en": fecha_bson(CORTE)},
            "docentes": [{"codigo": DOCENTE[d][1], "nombre_completo": f"{DOCENTE[d][2]} {DOCENTE[d][3]}"}
                         for d in s["docentes"]],
            "bloques": [{"dia_semana": b[0], "dia": DIAS[b[0]], "hora_inicio": hhmm(b[1]), "hora_fin": hhmm(b[2])}
                        for b in s["bloques"]],
            "gestor_responsable": {"codigo": GESTOR[s["gestor"]][1],
                                   "nombre_completo": f"{GESTOR[s['gestor']][2]} {GESTOR[s['gestor']][3]}"},
            "planes": [{"plan": ETIQUETA_PLAN[p], "ciclo_sugerido": CICLO[(p, s["curso"])],
                        "es_obligatorio": bool(OBLIG[(p, s["curso"])]),
                        "prerrequisitos": [CURSO[r]["codigo"] for r in PRERREQ[(p, s["curso"])]]}
                       for p in sorted(CURSOS_PLAN) if s["curso"] in CURSOS_PLAN[p]],
        }
        if s["turno"] in ("M", "T", "N"):
            doc["turno"] = {"M": "MAÑANA", "T": "TARDE", "N": "NOCHE"}[s["turno"]]
        if s["tipo"] == "MIXTA":
            doc["actividades_en_vivo"] = {"frecuencia": rnd.choice(["SEMANAL", "QUINCENAL"]),
                                          "asistencia_obligatoria": rnd.random() < 0.5}
        if s["tipo"] == "ASINCRONA":
            doc["observaciones"] = "Sin bloques de asistencia; las actividades se entregan por el aula virtual."
        oferta.append(doc)

    por_solicitud = {}
    for ev in EVENTOS:
        por_solicitud.setdefault(ev["id_solicitud_cambio"], []).append(ev)
    eventos_json, expedientes = [], []
    for id_sol in sorted(SOLICITUD):
        sol = SOLICITUD[id_sol]
        evs = sorted(por_solicitud[id_sol], key=lambda x: x["fecha"])
        for k, ev in enumerate(evs, start=1):
            ev["secuencia"] = k
            d = {"id_solicitud_cambio": id_sol, "secuencia": k, "tipo": ev["tipo"], "fecha": fecha_bson(ev["fecha"]),
                 "actor": ev["actor"], "detalle": ev["detalle"]}
            for campo in ("canal", "adjuntos", "aporte", "resultado"):
                if campo in ev:
                    d[campo] = ev[campo]
            eventos_json.append(d)
        e = est[sol["estudiante"]]
        det = DETALLE[sol["detalle"]]
        sec_o = SECCION[INSCRIPCION[sol["origen"]]["seccion"]]
        sec_d = SECCION[sol["destino"]]
        c = CURSO[det["curso"]]
        doc = {
            "id_solicitud_cambio": id_sol,
            "periodo": PERIODO[sol["periodo"]]["codigo"],
            "estudiante": {"codigo": e.codigo, "nombre_completo": f"{e.nombres} {e.apellidos}"},
            "curso": {"codigo": c["codigo"], "nombre": c["nombre"]},
            "seccion_origen": {"id_seccion": sec_o["id"], "codigo": sec_o["codigo"]},
            "seccion_destino": {"id_seccion": sec_d["id"], "codigo": sec_d["codigo"]},
            "motivo": {"categoria": sol["categoria"], "detalle": sol["motivo"]},
            "estado_referencial": sol["estado"],
            "registrada_en": fecha_bson(sol["fecha"]),
            "total_eventos": len(evs),
            "eventos_recientes": [{"secuencia": ev["secuencia"], "tipo": ev["tipo"], "fecha": fecha_bson(ev["fecha"]),
                                   "actor_rol": ev["actor"]["rol"], "detalle": ev["detalle"]}
                                  for ev in reversed(evs[-3:])],
            "sincronizado_en": fecha_bson(CORTE),
        }
        if sol["resolucion"] is not None:
            doc["resuelta_en"] = fecha_bson(sol["resolucion"])
        if sol["gestor"] is not None:
            doc["gestor_resolucion"] = {"codigo": GESTOR[sol["gestor"]][1]}
        expedientes.append(doc)

    for nombre, docs in (("oferta_seccion", oferta), ("expediente_solicitud", expedientes),
                         ("evento_solicitud", eventos_json)):
        with open(os.path.join(dir_mongo, "datos", f"{nombre}.json"), "w", encoding="utf-8") as fh:
            fh.write("[\n" + ",\n".join(json.dumps(d, ensure_ascii=False) for d in docs) + "\n]\n")

    resumen = {
        "semilla": SEMILLA, "fecha_corte_lima": CORTE.isoformat(),
        "sql_server": conteos, "total_filas_sql": sum(conteos.values()),
        "mongodb": {"oferta_seccion": len(oferta), "expediente_solicitud": len(expedientes),
                    "evento_solicitud": len(eventos_json)},
        "solicitudes_por_estado": {k: sum(1 for s in SOLICITUD.values() if s["estado"] == k)
                                   for k in ("PENDIENTE", "APROBADA", "RECHAZADA", "CANCELADA")},
        "secciones_periodo_vigente_por_estado": {k: sum(1 for s in SECCION.values() if s["periodo"] == 3 and s["estado"] == k)
                                                 for k in ("BORRADOR", "ABIERTA", "CERRADA")},
        "secciones_llenas_periodo_vigente": sum(1 for s in SECCION.values()
                                                if s["periodo"] == 3 and ocupacion[s["id"]] >= s["capacidad"]),
    }
    with open(os.path.join(dir_sql, "datos_csv", "_resumen_generacion.json"), "w", encoding="utf-8") as fh:
        json.dump(resumen, fh, ensure_ascii=False, indent=2)
    print(json.dumps(resumen, ensure_ascii=False, indent=2))


if __name__ == "__main__":
    main()
