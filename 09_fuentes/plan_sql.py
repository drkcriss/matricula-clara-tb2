# -*- coding: utf-8 -*-
"""Ejecuta un script con SET STATISTICS XML ON, guarda cada plan real como .sqlplan y resume sus operadores.

Uso: python plan_sql.py <script.sql> <carpeta_salida> <prefijo> [base_de_datos]
El .sqlplan se abre en SSMS (doble clic) y muestra el plan gráfico real.
"""
import os
import re
import subprocess
import sys

import defusedxml.ElementTree as ET   # analizador XML sin entidades externas

NS = {"p": "http://schemas.microsoft.com/sqlserver/2004/07/showplan"}


def ejecutar(script, base):
    carpeta, nombre = os.path.split(os.path.abspath(script))
    cmd = ["sqlcmd", "-S", ".", "-E", "-C", "-I", "-f", "65001", "-y", "0", "-d", base, "-i", nombre]
    r = subprocess.run(cmd, capture_output=True, cwd=carpeta)   # ruta relativa: evita problemas con tildes en la ruta
    return r.stdout.decode("utf-8", errors="replace")


def resumen_operadores(xml_texto):
    raiz = ET.fromstring(xml_texto)
    lineas = []
    for stmt in raiz.iter("{%s}StmtSimple" % NS["p"]):
        texto = (stmt.get("StatementText") or "").strip().replace("\r", " ").replace("\n", " ")
        costo = stmt.get("StatementSubTreeCost")
        if stmt.find("p:QueryPlan", NS) is None:
            continue
        lineas.append(f"SENTENCIA (costo estimado {costo}): {texto[:110]}")
        qp = stmt.find("p:QueryPlan", NS)
        faltantes = qp.find("p:MissingIndexes", NS)
        if faltantes is not None:
            for grupo in faltantes.findall("p:MissingIndexGroup", NS):
                for mi in grupo.findall("p:MissingIndex", NS):
                    cols = [f"{cg.get('Usage')}: " + ", ".join(c.get("Name") for c in cg.findall("p:Column", NS))
                            for cg in mi.findall("p:ColumnGroup", NS)]
                    lineas.append(f"  INDICE FALTANTE sugerido por el optimizador (impacto {grupo.get('Impact')}%): "
                                  f"{mi.get('Table')} -> {'; '.join(cols)}")

        def recorrer(nodo, nivel):
            for rel in nodo.findall("p:RelOp", NS):
                fisico, logico = rel.get("PhysicalOp"), rel.get("LogicalOp")
                est = float(rel.get("EstimateRows", "0"))
                reales = lecturas = ejecuciones = 0
                rt = rel.find("p:RunTimeInformation", NS)
                if rt is not None:
                    for c in rt.findall("p:RunTimeCountersPerThread", NS):
                        reales += int(c.get("ActualRows", "0"))
                        lecturas += int(c.get("ActualLogicalReads", "0"))
                        ejecuciones += int(c.get("ActualExecutions", "0"))
                objeto = ""
                for hijo in rel:
                    ob = hijo.find("p:Object", NS)
                    if ob is not None:
                        objeto = f" [{(ob.get('Table') or '').strip('[]')}.{(ob.get('Index') or '').strip('[]')}]"
                        break
                nombre = fisico if fisico == logico else f"{fisico} ({logico})"
                lineas.append(f"  {'|  ' * nivel}{nombre}{objeto}  filas est.={est:.0f} reales={reales} "
                              f"ejec.={ejecuciones} lecturas={lecturas} costo={rel.get('EstimatedTotalSubtreeCost')}")
                for hijo in rel:
                    recorrer(hijo, nivel + 1)

        recorrer(qp, 0)
    return lineas


def main():
    script, carpeta, prefijo = sys.argv[1], sys.argv[2], sys.argv[3]
    base = sys.argv[4] if len(sys.argv) > 4 else "MatriculaClara_TB2_Dev"
    os.makedirs(carpeta, exist_ok=True)
    salida = ejecutar(script, base)
    planes = re.findall(r"<ShowPlanXML.*?</ShowPlanXML>", salida, flags=re.S)
    informe = []
    for n, plan in enumerate(planes, start=1):
        ruta = os.path.join(carpeta, f"{prefijo}_{n:02d}.sqlplan")
        with open(ruta, "w", encoding="utf-16") as fh:
            fh.write(plan)
        informe.append(f"### {os.path.basename(ruta)}")
        informe.extend(resumen_operadores(plan))
    otros = re.sub(r"<ShowPlanXML.*?</ShowPlanXML>", "[plan XML guardado]", salida, flags=re.S)
    with open(os.path.join(carpeta, f"{prefijo}_resumen.txt"), "w", encoding="utf-8") as fh:
        fh.write("\n".join(informe) + "\n\n----- salida de sqlcmd (sin el XML) -----\n" + otros)
    print("\n".join(informe))


if __name__ == "__main__":
    main()
