# Matrícula Clara: base de datos (TB2)

Trabajo final del curso Diseño de Base de Datos (1ASI0400) de la UPC, NRC 16713, periodo 2026-20.

Base de datos para la matrícula y los cambios de sección de estudiantes universitarios. SQL Server guarda la
matrícula, los cupos y las decisiones sobre las solicitudes; MongoDB guarda una copia de lectura de la oferta y el
seguimiento de cada solicitud. Todos los datos son sintéticos: ninguno corresponde a personas reales.

**Equipo:** Cristian John Jimenez Abarca (Team Leader), Ricardo Joel Rocha Flores, Daniel Alonso Olivera Torres y
Alexis Ival Segura Esteban.

## Contenido

| Carpeta | Qué contiene |
|---|---|
| `01_sql_server` | Scripts 00 a 08 de SQL Server, la prueba con dos sesiones (`07b_*`), `reconstruir_base.cmd` y los datos sintéticos en CSV (`datos_csv`, un archivo por tabla). |
| `02_mongodb` | Scripts 01 a 04 de MongoDB, `ejecutar_todo.cmd`, los datos de las tres colecciones (`datos`) y las evidencias en consola `05_verificar_entorno.js` y `06_ejemplo_rechazo_validacion.js`. |
| `03_modelo_erd` | Modelo físico editable de ERD Editor (`matricula_clara.erd.json`) y vistas lógicas. |
| `04_modelo_hackolade` | Modelo editable de Hackolade (`matricula_clara_mongodb.hck.json`), su diagrama, la documentación que genera Hackolade, su script y los esquemas exportados desde MongoDB. |
| `05_diagramas` | Figuras del informe: modelo lógico y físico (TB1), diagrama de Hackolade, capturas de SSMS y de mongosh y gráficos con los resultados. |
| `06_evidencias` | Registros reales de cada script, resultados de las 20 consultas (CSV y JSON) y planes de ejecución `.sqlplan`. |
| `07_entrevistas` | Enlaces de las entrevistas E01, E02 y A01. Va solo en el archivo de artefactos entregado; no se publica en el repositorio. |
| `08_demo` | Guiones de la demostración: `demo_sql_server.sql` y `demo_mongodb.js`. |
| `09_fuentes` | Generador de los datos sintéticos y programas que ejecutan los scripts y guardan la evidencia. |

## Cómo reproducir los resultados

**SQL Server** (2019 o superior, autenticación de Windows):

1. `01_sql_server\reconstruir_base.cmd` crea `MatriculaClara_TB2_Dev` y ejecuta los scripts 00 a 06.
2. En SSMS, o con `sqlcmd -I -f 65001`, ejecutar `07_pruebas_transaccionales.sql` y `08_consultas.sql`.

La base `matriculaclara_tb1_prueba` del TB1 no se toca.

**MongoDB** (servidor en marcha y `mongosh` en el PATH):

1. `02_mongodb\ejecutar_todo.cmd [uri]` crea `matricula_clara_tb2` y ejecuta los scripts 01 a 04. Sin argumento usa
   `mongodb://localhost:27017`.

Los datos se generan con una semilla fija (16713) y las consultas no dependen de la fecha del equipo, así que los
resultados deben coincidir con los del informe.

## Resultados registrados

- 45 de 45 casos de prueba de SQL Server conformes, entre ellos cupo, cruce de horarios, rollback y dos sesiones
  que compiten por la última vacante.
- 23 de 23 pruebas de validación de esquema en MongoDB conformes.
- Plan de ejecución: el conteo de cupo bajó de 105 a 2 lecturas lógicas y el reporte de ocupación, de 41 113 a 2 798.
- Ejecución registrada en `06_evidencias`: SQL Server 17.0.1000.7 (27 de noviembre de 2026) y MongoDB 9.0.8
  (26 de noviembre de 2026).
