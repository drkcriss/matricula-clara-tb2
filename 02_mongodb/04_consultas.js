// Matrícula Clara | TB2 | Diseño de Base de Datos (1ASI0400) | NRC 16713
// Script 04 (MongoDB): las 8 consultas de la base no relacional (sección 4.4.2 del informe).
// Están organizadas en cuatro bloques de dos consultas, uno por integrante. Cada consulta indica la pregunta
// que resuelve y la técnica principal. Son de solo lectura.
//
// Uso:  mongosh "mongodb://localhost:27017" --file 04_consultas.js
// Las fechas se guardan en UTC; las consultas las muestran en hora de Lima con $dateToString.

db = db.getSiblingDB("matricula_clara_tb2");

const salida = {};
function mostrar(codigo, resultado) {
  salida[codigo] = resultado;
  print("===== " + codigo + " =====");
  printjson(resultado);
}

/* =====================================================================================
   BLOQUE A. OFERTA ACADÉMICA Y CUPOS (colección oferta_seccion)
   ===================================================================================== */

// >>> M01
// Pregunta: ¿qué secciones abiertas de Diseño de Base de Datos (BDD201) muestran vacantes, en qué horario y con qué docente?
// Técnica: find() con igualdad sobre un campo embebido, $gt, proyección de subcampos y sort(). Es la misma pregunta
//          de la consulta S01 de SQL Server: aquí se resuelve con una sola lectura, sin JOIN.
mostrar("M01", db.oferta_seccion.find(
  { "curso.codigo": "BDD201", estado: "ABIERTA", "vacantes_referenciales.valor": { $gt: 0 } },
  { _id: 0, codigo_seccion: 1, tipo_dictado: 1, capacidad: 1, "vacantes_referenciales.valor": 1,
    "bloques.dia": 1, "bloques.hora_inicio": 1, "bloques.hora_fin": 1, "docentes.nombre_completo": 1 }
).sort({ "vacantes_referenciales.valor": -1, codigo_seccion: 1 }).toArray());
// <<<

// >>> M02
// Pregunta: ¿qué secciones abiertas con vacantes tienen clase de noche (desde las 18:00) un lunes o un miércoles?
// Técnica: $elemMatch sobre el arreglo de bloques embebidos (las dos condiciones deben cumplirse en el mismo bloque),
//          $in, $gte, limit() y countDocuments() con el mismo filtro.
const filtroNoche = {
  estado: "ABIERTA",
  "vacantes_referenciales.valor": { $gte: 1 },
  bloques: { $elemMatch: { dia_semana: { $in: [1, 3] }, hora_inicio: { $gte: "18:00" } } }
};
mostrar("M02", {
  total_de_secciones: db.oferta_seccion.countDocuments(filtroNoche),
  primeras_8: db.oferta_seccion.find(
    filtroNoche,
    { _id: 0, "curso.codigo": 1, codigo_seccion: 1, "vacantes_referenciales.valor": 1,
      "bloques.dia": 1, "bloques.hora_inicio": 1, "bloques.hora_fin": 1 }
  ).sort({ "curso.codigo": 1, codigo_seccion: 1 }).limit(8).toArray()
});
// <<<

/* =====================================================================================
   BLOQUE B. MATRÍCULA Y HORARIO DEL ESTUDIANTE (colección oferta_seccion)
   ===================================================================================== */

// >>> M03
// Pregunta: un estudiante del plan ISW-2026 arma su horario de mañana con cursos de ciclo 2:
//           ¿qué secciones abiertas con bloques de asistencia y 5 o más vacantes puede revisar?
// Técnica: $elemMatch sobre el arreglo planes (plan y ciclo en el mismo elemento), $ne, $gte, proyección y sort().
mostrar("M03", db.oferta_seccion.find(
  { estado: "ABIERTA", turno: "MAÑANA", tipo_dictado: { $ne: "ASINCRONA" },
    planes: { $elemMatch: { plan: "ISW-2026", ciclo_sugerido: 2 } },
    "vacantes_referenciales.valor": { $gte: 5 } },
  { _id: 0, "curso.codigo": 1, "curso.creditos": 1, codigo_seccion: 1, tipo_dictado: 1,
    "vacantes_referenciales.valor": 1, "bloques.dia": 1, "bloques.hora_inicio": 1 }
).sort({ "curso.codigo": 1, "vacantes_referenciales.valor": -1 }).toArray());
// <<<

// >>> M04
// Pregunta: ¿qué cursos ofrecen alguna sección abierta sin asistencia obligatoria a clases en vivo
//           (asíncrona, o mixta con asistencia no obligatoria) y cuántas secciones son de cada tipo?
// Técnica: $or con un campo opcional (actividades_en_vivo solo existe en secciones MIXTA), distinct() y countDocuments().
const filtroFlexible = {
  estado: "ABIERTA",
  $or: [
    { tipo_dictado: "ASINCRONA" },
    { tipo_dictado: "MIXTA", "actividades_en_vivo.asistencia_obligatoria": false }
  ]
};
mostrar("M04", {
  secciones_asincronas: db.oferta_seccion.countDocuments({ estado: "ABIERTA", tipo_dictado: "ASINCRONA" }),
  secciones_mixtas_sin_asistencia_obligatoria: db.oferta_seccion.countDocuments(
    { estado: "ABIERTA", tipo_dictado: "MIXTA", "actividades_en_vivo.asistencia_obligatoria": false }),
  total_de_secciones: db.oferta_seccion.countDocuments(filtroFlexible),
  cursos_con_alguna_de_esas_secciones: db.oferta_seccion.distinct("curso.codigo", filtroFlexible)
});
// <<<

/* =====================================================================================
   BLOQUE C. SOLICITUDES DE CAMBIO Y DECISIONES (colección expediente_solicitud)
   ===================================================================================== */

// >>> M05
// Pregunta: ¿qué solicitudes pendientes de 2026-20 ya tienen un aporte académico del docente entre sus eventos recientes
//           y pueden pasar a revisión del gestor? (de la más antigua a la más reciente)
// Técnica: find() sobre un campo de un arreglo embebido, proyección con $dateToString (hora de Lima), sort() y limit().
const filtroAporte = { periodo: "2026-20", estado_referencial: "PENDIENTE", "eventos_recientes.tipo": "APORTE_ACADEMICO" };
mostrar("M05", {
  total_de_solicitudes: db.expediente_solicitud.countDocuments(filtroAporte),
  primeras_8: db.expediente_solicitud.find(
    filtroAporte,
    { _id: 0, id_solicitud_cambio: 1, estudiante: "$estudiante.codigo", curso: "$curso.codigo",
      origen: "$seccion_origen.codigo", destino: "$seccion_destino.codigo", motivo: "$motivo.categoria",
      registrada: { $dateToString: { date: "$registrada_en", format: "%Y-%m-%d %H:%M", timezone: "America/Lima" } },
      total_eventos: 1 }
  ).sort({ registrada_en: 1 }).limit(8).toArray()
});
// <<<

// >>> M06
// Pregunta: ¿qué motivos alegan los estudiantes, cuántas de esas solicitudes resolvió un gestor
//           y qué proporción se aprobó?
// Técnica: aggregate() con $match, $group ($sum, $cond, $avg), $project con $round y $sort.
//          La categoría del motivo solo existe en MongoDB: en SQL Server el motivo es texto libre.
mostrar("M06", db.expediente_solicitud.aggregate([
  { $match: { estado_referencial: { $in: ["APROBADA", "RECHAZADA"] } } },
  { $group: {
      _id: "$motivo.categoria",
      resueltas: { $sum: 1 },
      aprobadas: { $sum: { $cond: [{ $eq: ["$estado_referencial", "APROBADA"] }, 1, 0] } },
      horas_promedio: { $avg: { $divide: [{ $subtract: ["$resuelta_en", "$registrada_en"] }, 3600000] } }
  } },
  { $project: {
      _id: 0, categoria: "$_id", resueltas: 1, aprobadas: 1,
      aprobacion_pct: { $round: [{ $multiply: [{ $divide: ["$aprobadas", "$resueltas"] }, 100] }, 1] },
      horas_promedio: { $round: ["$horas_promedio", 1] }
  } },
  { $sort: { resueltas: -1 } }
]).toArray());
// <<<

/* =====================================================================================
   BLOQUE D. SEGUIMIENTO Y ANÁLISIS (colecciones evento_solicitud y expediente_solicitud)
   ===================================================================================== */

// >>> M07
// Pregunta: ¿cuál es la historia completa de la solicitud 741 (la misma de la consulta S10 de SQL Server)
//           y qué parte de esa historia guarda el expediente?
// Técnica: find() + sort() sobre evento_solicitud (historial completo) y findOne() sobre expediente_solicitud
//          (subconjunto de los 3 eventos más recientes). Muestra el patrón de subconjunto en los datos.
mostrar("M07", {
  historial_completo: db.evento_solicitud.find(
    { id_solicitud_cambio: 741 },
    { _id: 0, secuencia: 1, tipo: 1, rol: "$actor.rol",
      fecha: { $dateToString: { date: "$fecha", format: "%Y-%m-%d %H:%M", timezone: "America/Lima" } },
      canal: 1, resultado: 1, observacion_docente: "$aporte.observacion", detalle: 1 }
  ).sort({ secuencia: 1 }).toArray(),
  expediente: db.expediente_solicitud.findOne(
    { id_solicitud_cambio: 741 },
    { _id: 0, estado_referencial: 1, total_eventos: 1, "eventos_recientes.secuencia": 1, "eventos_recientes.tipo": 1 })
});
// <<<

// >>> M08
// Pregunta: ¿qué constancias adjuntan los estudiantes al registrar su solicitud, en qué categorías de motivo
//           y cómo terminaron esas solicitudes?
// Técnica: aggregate() con $match ($exists), $unwind del arreglo adjuntos, $lookup hacia expediente_solicitud,
//          $group con $sum y $avg, y $sort. El campo adjuntos es opcional: solo lo tienen algunos eventos REGISTRO.
mostrar("M08", db.evento_solicitud.aggregate([
  { $match: { tipo: "REGISTRO", adjuntos: { $exists: true } } },
  { $unwind: "$adjuntos" },
  { $lookup: { from: "expediente_solicitud", localField: "id_solicitud_cambio",
               foreignField: "id_solicitud_cambio", as: "expediente" } },
  { $unwind: "$expediente" },
  { $group: {
      _id: { categoria: "$expediente.motivo.categoria", archivo: "$adjuntos.nombre" },
      solicitudes: { $sum: 1 },
      aprobadas: { $sum: { $cond: [{ $eq: ["$expediente.estado_referencial", "APROBADA"] }, 1, 0] } },
      rechazadas: { $sum: { $cond: [{ $eq: ["$expediente.estado_referencial", "RECHAZADA"] }, 1, 0] } },
      tamano_promedio_kb: { $avg: "$adjuntos.tamano_kb" }
  } },
  { $project: { _id: 0, categoria: "$_id.categoria", archivo: "$_id.archivo", solicitudes: 1, aprobadas: 1,
                rechazadas: 1, tamano_promedio_kb: { $round: ["$tamano_promedio_kb", 0] } } },
  { $sort: { categoria: 1 } }
]).toArray());
// <<<

print("RESULTADOS_JSON_INICIO");
print(EJSON.stringify(salida, { relaxed: true }));
print("RESULTADOS_JSON_FIN");
print("CONSULTAS_EJECUTADAS: " + Object.keys(salida).length);
