# -*- coding: utf-8 -*-
"""Matrícula Clara | TB2 | Figuras del informe elaboradas a partir de la evidencia real (dibujadas con Pillow).

Genera en 02_artefactos/05_diagramas/tb2:
  reparto_datos.png ............ qué guarda cada base y en qué sentido viaja la copia (elaboración propia)
  lecturas_plan.png ............ lecturas lógicas antes y después del índice (script 06)
  concurrencia_cp03.png ........ línea de tiempo de las dos sesiones de la prueba CP03 (script 07b)
  s05_carga_creditos.png ....... resultado de la consulta S05
  m06_motivos.png .............. resultado de la consulta M06
  hackolade_arbol_expediente.png  árbol de expediente_solicitud tomado de la documentación de Hackolade
Las capturas de SSMS se toman aparte con capturar_ventana.ps1.

Uso: python generar_figuras.py <raiz TB2>
"""
import os
import re
import sys

from PIL import Image, ImageDraw, ImageFont

import datos_evidencia

PPP = 300                       # píxeles por pulgada
ANCHO = int(6.5 * PPP)          # ancho útil de la página
AZUL, GRIS, VERDE, ROJO, NEGRO = (47, 95, 138), (140, 140, 140), (60, 122, 78), (169, 68, 66), (0, 0, 0)
CARPETA_FUENTES = os.path.join(os.environ.get("WINDIR", r"C:\Windows"), "Fonts")


def fuente(pt, estilo=""):
    archivo = {"": "times.ttf", "b": "timesbd.ttf", "i": "timesi.ttf"}[estilo]
    return ImageFont.truetype(os.path.join(CARPETA_FUENTES, archivo), int(pt * PPP / 72))


class Lienzo:
    def __init__(self, alto_pulgadas):
        self.im = Image.new("RGB", (ANCHO, int(alto_pulgadas * PPP)), "white")
        self.d = ImageDraw.Draw(self.im)

    def texto(self, x, y, txt, pt=10, estilo="", color=NEGRO, ancla="la"):
        self.d.text((x, y), txt, font=fuente(pt, estilo), fill=color, anchor=ancla)

    def ancho_texto(self, txt, pt=10, estilo=""):
        return self.d.textlength(txt, font=fuente(pt, estilo))

    def guardar(self, ruta):
        self.im.save(ruta, dpi=(PPP, PPP))
        print("figura:", os.path.basename(ruta), self.im.size)


def reparto(ruta):
    L = Lienzo(3.3)
    d = L.d

    def caja(x, y, w, h, titulo, lineas, color):
        d.rounded_rectangle((x, y, x + w, y + h), radius=28, outline=color, width=6, fill="white")
        L.texto(x + w / 2, y + 62, titulo, 12, "b", color, "mm")
        for k, linea in enumerate(lineas):
            L.texto(x + 44, y + 150 + k * 80, linea, 10)

    w, h, y = 760, 620, 110
    caja(30, y, w, h, "SQL Server (decide)",
         ["Matrícula y cursos matriculados", "Inscripción vigente de cada curso", "Capacidad y cupo de cada sección",
          "Solicitud, estado, gestor y fecha", "Procedimientos, triggers y transacciones"], AZUL)
    caja(ANCHO - 30 - w, y, w, h, "MongoDB (muestra y registra)",
         ["oferta_seccion: copia de lectura", "expediente_solicitud: contexto y", "    tres eventos recientes",
          "evento_solicitud: historial completo", "Validación con $jsonSchema"], VERDE)
    x0, x1, ym = 30 + w + 24, ANCHO - 30 - w - 24, y + h // 2
    d.line((x0, ym, x1 - 30, ym), fill=NEGRO, width=7)
    d.polygon([(x1, ym), (x1 - 44, ym - 26), (x1 - 44, ym + 26)], fill=NEGRO)
    cx = (x0 + x1) / 2
    L.texto(cx, ym - 110, "copia en un", 9.5, "", NEGRO, "mm")
    L.texto(cx, ym - 60, "solo sentido", 9.5, "", NEGRO, "mm")
    L.texto(cx, ym + 62, "id_seccion", 8.5, "i", NEGRO, "mm")
    L.texto(cx, ym + 108, "id_solicitud_cambio", 8.5, "i", NEGRO, "mm")
    L.texto(ANCHO / 2, y + h + 90, "Si las dos bases difieren, vale SQL Server: las vacantes de MongoDB son referenciales.",
            10, "", NEGRO, "mm")
    L.guardar(ruta)


def barras_verticales(L, x, y, w, h, etiquetas, valores, titulo, resaltada):
    d = L.d
    L.texto(x + w / 2, y - 70, titulo, 10.5, "b", NEGRO, "mm")
    base = y + h
    d.line((x, base, x + w, base), fill=NEGRO, width=4)
    paso = w / len(valores)
    maximo = max(valores)
    for k, (etiqueta, v) in enumerate(zip(etiquetas, valores)):
        alto = max(int((h - 80) * v / maximo), 6)
        bx = x + k * paso + paso * 0.22
        d.rectangle((bx, base - alto, bx + paso * 0.56, base), fill=AZUL if k == resaltada else GRIS)
        L.texto(bx + paso * 0.28, base - alto - 14, datos_evidencia.miles(v), 10, "", NEGRO, "ms")
        for n, linea in enumerate(etiqueta.split("\n")):
            L.texto(bx + paso * 0.28, base + 26 + n * 46, linea, 9, "", NEGRO, "ma")


def lecturas(D, ruta):
    o = D["opt"]
    claves = ("1 ANTES", "2 MEJORA 1", "3 MEJORA 2")
    etiquetas = ["Antes", "Mejora 1:\níndice filtrado", "Mejora 2:\ncon INCLUDE"]
    L = Lienzo(3.0)
    L.texto(40, 28, "Lecturas lógicas", 9.5, "i")
    barras_verticales(L, 90, 190, 800, 540, etiquetas, [o[k]["a_lecturas"] for k in claves], "Consulta A: conteo de cupo", 2)
    barras_verticales(L, 1050, 190, 800, 540, etiquetas, [o[k]["b_total"] for k in claves], "Consulta B: reporte de ocupación", 2)
    L.guardar(ruta)


def concurrencia(D, ruta):
    eventos = []
    for linea in D["concurrencia_lineas"]:
        m = re.match(r"\s*([AB])\s+(\d\d):(\d\d):(\d\d)\.(\d+)\s*\|\s*(.+)", linea)
        if m:
            t = int(m.group(2)) * 3600 + int(m.group(3)) * 60 + int(m.group(4)) + int(m.group(5)) / 1000
            eventos.append((m.group(1), t))
    t0 = min(t for _, t in eventos)
    ta = [t - t0 for s, t in eventos if s == "A"]
    tb = [t - t0 for s, t in eventos if s == "B"]
    total = max(ta + tb)
    L = Lienzo(2.5)
    d = L.d
    x0, x1 = 330, ANCHO - 90
    esc = (x1 - x0) / (total * 1.03)
    ya, yb, eje = 250, 470, 610

    def px(t):
        return x0 + t * esc

    L.texto(60, ya, "Sesión A", 10.5, "b", AZUL, "lm")
    L.texto(60, yb, "Sesión B", 10.5, "b", ROJO, "lm")
    d.line((px(min(ta)), ya, px(max(ta)), ya), fill=AZUL, width=34)
    d.line((px(min(tb)), yb, px(max(tb)), yb), fill=(214, 150, 148), width=34)
    for t in ta:
        d.ellipse((px(t) - 11, ya - 11, px(t) + 11, ya + 11), fill=NEGRO)
    for t in tb:
        d.ellipse((px(t) - 11, yb - 11, px(t) + 11, yb + 11), fill=NEGRO)
    L.texto(px(min(ta)), ya - 78, "A toma la última vacante y mantiene abierta su transacción", 9.5)
    L.texto(px(max(ta)), ya + 34, "COMMIT de A", 9.5, "", NEGRO, "ma")
    L.texto(px(min(tb)), yb - 76, f"B pide la misma vacante y espera {max(tb) - min(tb):.1f} s", 9.5)
    L.texto(px(max(tb)), yb + 34, "B recibe el error 52013", 9.5, "", NEGRO, "ra")
    d.line((x0, eje, x1, eje), fill=NEGRO, width=4)
    for s in range(0, int(total) + 1, 2):
        d.line((px(s), eje, px(s), eje + 16), fill=NEGRO, width=4)
        L.texto(px(s), eje + 24, str(s), 9, "", NEGRO, "ma")
    L.texto((x0 + x1) / 2, eje + 78, "Segundos desde el inicio de la sesión A", 9.5, "", NEGRO, "ma")
    L.guardar(ruta)


def barras_horizontales(L, y, etiquetas, series, colores, textos, eje_titulo, alto_fila=96):
    d = L.d
    x0 = int(max(L.ancho_texto(e, 10) for e in etiquetas)) + 70
    x1 = ANCHO - 330
    maximo = max(sum(v) for v in zip(*series))
    for k, etiqueta in enumerate(etiquetas):
        cy = y + k * alto_fila + alto_fila / 2
        L.texto(x0 - 22, cy, etiqueta, 10, "", NEGRO, "rm")
        x = x0
        for serie, color in zip(series, colores):
            w = (x1 - x0) * serie[k] / maximo
            d.rectangle((x, cy - alto_fila * 0.31, x + w, cy + alto_fila * 0.31), fill=color)
            x += w
        L.texto(x + 18, cy, textos[k], 10, "", NEGRO, "lm")
    base = y + len(etiquetas) * alto_fila + 8
    d.line((x0, y, x0, base), fill=NEGRO, width=4)
    L.texto((x0 + x1) / 2, base + 28, eje_titulo, 9.5, "", NEGRO, "ma")
    return x0, base


def s05(D, ruta):
    cab, filas = D["consultas_sql"]["S05"]["resultados"][0]
    i_t, i_e, i_p = cab.index("tramo"), cab.index("estudiantes"), cab.index("porcentaje")
    L = Lienzo(1.95)
    barras_horizontales(L, 40, [f[i_t] for f in filas], [[int(f[i_e]) for f in filas]], [AZUL],
                        [f"{f[i_e]} ({f[i_p]} %)" for f in filas], "Estudiantes matriculados en 2026-20")
    L.guardar(ruta)


def m06(D, ruta):
    r = D["consultas_mongo"]["M06"]["resultado"]
    cats = [d["categoria"].replace("_", " ").capitalize() for d in r]
    apro = [d["aprobadas"] for d in r]
    rech = [d["resueltas"] - d["aprobadas"] for d in r]
    L = Lienzo(3.3)
    x0, base = barras_horizontales(L, 40, cats, [apro, rech], [VERDE, GRIS], [f"{d['aprobacion_pct']} %" for d in r],
                                   "Solicitudes resueltas (a la derecha, porcentaje de aprobación)", 92)
    y = base + 110
    L.d.rectangle((x0, y, x0 + 46, y + 34), fill=VERDE)
    L.texto(x0 + 62, y + 17, "Aprobadas", 9.5, "", NEGRO, "lm")
    L.d.rectangle((x0 + 330, y, x0 + 376, y + 34), fill=GRIS)
    L.texto(x0 + 392, y + 17, "Rechazadas", 9.5, "", NEGRO, "lm")
    L.guardar(ruta)


def arbol_hackolade(raiz, ruta):
    import pymupdf
    pdf = os.path.join(raiz, "02_artefactos", "04_modelo_hackolade", "matricula_clara_mongodb_documentacion.pdf")
    doc = pymupdf.open(pdf)
    for pagina in doc:
        if "expediente_solicitud Tree Diagram" in pagina.get_text():
            mayor = max(pagina.get_images(full=True), key=lambda i: i[2] * i[3])
            pix = pymupdf.Pixmap(doc, mayor[0])
            if pix.n - pix.alpha >= 4:
                pix = pymupdf.Pixmap(pymupdf.csRGB, pix)
            pix.save(ruta)
            im = Image.open(ruta).convert("RGBA")
            fondo = Image.new("RGBA", im.size, "white")
            fondo.alpha_composite(im)
            fondo.convert("RGB").save(ruta)
            print("figura:", os.path.basename(ruta), im.size)
            return
    print("AVISO: no se encontró el árbol de expediente_solicitud en la documentación de Hackolade")


def main():
    raiz = sys.argv[1]
    destino = os.path.join(raiz, "02_artefactos", "05_diagramas", "tb2")
    os.makedirs(destino, exist_ok=True)
    D = datos_evidencia.cargar(raiz)
    reparto(os.path.join(destino, "reparto_datos.png"))
    lecturas(D, os.path.join(destino, "lecturas_plan.png"))
    concurrencia(D, os.path.join(destino, "concurrencia_cp03.png"))
    s05(D, os.path.join(destino, "s05_carga_creditos.png"))
    m06(D, os.path.join(destino, "m06_motivos.png"))
    arbol_hackolade(raiz, os.path.join(destino, "hackolade_arbol_expediente.png"))


if __name__ == "__main__":
    main()
