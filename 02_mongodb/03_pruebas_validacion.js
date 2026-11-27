// Matrícula Clara | TB2 | Diseño de Base de Datos (1ASI0400) | NRC 16713
// Script 03 (MongoDB): prueba que cada colección ACEPTA un documento válido y RECHAZA documentos inválidos.
// Cada caso inserta (o actualiza) un documento de prueba y anota lo ocurrido. Los documentos válidos de prueba
// se eliminan al terminar: la base queda con la misma cantidad de documentos.
// Un rechazo del validador llega como MongoServerError con código 121 (DocumentValidationFailure).
//
// Uso:  mongosh "mongodb://localhost:27017" --file 03_pruebas_validacion.js

db = db.getSiblingDB("matricula_clara_tb2");

const antes = {
  oferta_seccion: db.oferta_seccion.countDocuments({}),
  expediente_solicitud: db.expediente_solicitud.countDocuments({}),
  evento_solicitud: db.evento_solicitud.countDocuments({})
};
const resultados = [];

// Busca en errInfo la primera regla incumplida para mostrarla en una línea.
function reglaIncumplida(errInfo) {
  function bajar(nodo, ruta) {
    if (!nodo || typeof nodo !== "object") return null;
    if (Array.isArray(nodo)) {
      for (const hijo of nodo) { const r = bajar(hijo, ruta); if (r) return r; }
      return null;
    }
    const aqui = nodo.propertyName ? ruta.concat(nodo.propertyName) : ruta;
    for (const clave of ["propertiesNotSatisfied", "schemaRulesNotSatisfied", "details", "clausesNotSatisfied"]) {
      if (nodo[clave]) { const r = bajar(nodo[clave], aqui); if (r) return r; }
    }
    if (nodo.itemsNotSatisfied || (nodo.operatorName === "items" && nodo.details)) {
      const r = bajar(nodo.details, aqui.concat("[" + nodo.itemIndex + "]")); if (r) return r;
    }
    if (nodo.operatorName && !["properties", "$jsonSchema", "$and", "items"].includes(nodo.operatorName)) {
      let extra = "";
      if (nodo.missingProperties) extra = " " + JSON.stringify(nodo.missingProperties);
      else if (nodo.additionalProperties) extra = " " + JSON.stringify(nodo.additionalProperties);
      else if (nodo.specifiedAs) extra = " " + JSON.stringify(nodo.specifiedAs);
      return (aqui.length ? aqui.join(".") + ": " : "") + nodo.operatorName + extra;
    }
    return null;
  }
  return bajar(errInfo && errInfo.details, []) || "regla no identificada";
}

function probar(caso, coleccion, descripcion, esperaAceptar, operacion) {
  let obtenido, conforme;
  try {
    operacion();
    obtenido = "Aceptado";
    conforme = esperaAceptar;
  } catch (e) {
    if (e.code === 121) {
      obtenido = "Rechazado (121): " + reglaIncumplida(e.errInfo);
      conforme = !esperaAceptar;
    } else {
      obtenido = "Error " + e.code + ": " + e.message;
      conforme = false;
    }
  }
  resultados.push({ caso: caso, coleccion: coleccion, descripcion: descripcion,
                    esperado: esperaAceptar ? "Aceptado" : "Rechazado (121)", obtenido: obtenido,
                    conforme: conforme ? "SI" : "NO" });
}

function copia(x) { return EJSON.parse(EJSON.stringify(x)); }

// ------------------------------------------------------------------------------------------------ oferta_seccion
const ofertaValida = {
  id_seccion: NumberInt(990001),
  periodo: "2026-20",
  curso: { codigo: "BDD201", nombre: "Diseño de Base de Datos", creditos: 4.0 },
  codigo_seccion: "X01",
  tipo_dictado: "SINCRONA",
  estado: "ABIERTA",
  capacidad: NumberInt(30),
  vacantes_referenciales: { valor: NumberInt(12), actualizado_en: new Date("2026-08-19T17:00:00Z") },
  docentes: [{ codigo: "D0001", nombre_completo: "Docente De Prueba" }],
  bloques: [{ dia_semana: NumberInt(1), dia: "lunes", hora_inicio: "18:00", hora_fin: "20:00" }],
  turno: "NOCHE",
  gestor_responsable: { codigo: "G001", nombre_completo: "Gestor De Prueba" },
  planes: [{ plan: "ISW-2026", ciclo_sugerido: NumberInt(2), es_obligatorio: true, prerrequisitos: ["PRG101"] }]
};

probar("O01", "oferta_seccion", "Documento completo y coherente", true,
       () => db.oferta_seccion.insertOne(copiaOferta({})));
probar("O02", "oferta_seccion", "capacidad = 0 (mínimo 1)", false,
       () => db.oferta_seccion.insertOne(copiaOferta({ id_seccion: NumberInt(990002), capacidad: NumberInt(0), vacantes_referenciales: { valor: NumberInt(0), actualizado_en: new Date() } })));
probar("O03", "oferta_seccion", "estado = 'LLENA' (no está en la lista permitida)", false,
       () => db.oferta_seccion.insertOne(copiaOferta({ id_seccion: NumberInt(990003), estado: "LLENA" })));
probar("O04", "oferta_seccion", "hora_inicio = '25:00' (patrón HH:MM)", false,
       () => db.oferta_seccion.insertOne(copiaOferta({ id_seccion: NumberInt(990004),
            bloques: [{ dia_semana: NumberInt(1), dia: "lunes", hora_inicio: "25:00", hora_fin: "27:00" }] })));
probar("O05", "oferta_seccion", "Falta el campo obligatorio curso", false,
       () => { const d = copiaOferta({ id_seccion: NumberInt(990005) }); delete d.curso; db.oferta_seccion.insertOne(d); });
probar("O06", "oferta_seccion", "Campo no previsto cupos_reservados (aquí no se reservan vacantes)", false,
       () => db.oferta_seccion.insertOne(copiaOferta({ id_seccion: NumberInt(990006), cupos_reservados: NumberInt(3) })));
probar("O07", "oferta_seccion", "vacantes_referenciales.valor (40) mayor que capacidad (30)", false,
       () => db.oferta_seccion.insertOne(copiaOferta({ id_seccion: NumberInt(990007),
            vacantes_referenciales: { valor: NumberInt(40), actualizado_en: new Date() } })));
probar("O08", "oferta_seccion", "Actualizar el documento válido con tipo_dictado = 'PRESENCIAL'", false,
       () => db.oferta_seccion.updateOne({ id_seccion: 990001 }, { $set: { tipo_dictado: "PRESENCIAL" } }));
probar("O09", "oferta_seccion", "Actualizar las vacantes referenciales del documento válido (12 a 11)", true,
       () => db.oferta_seccion.updateOne({ id_seccion: 990001 },
            { $set: { vacantes_referenciales: { valor: NumberInt(11), actualizado_en: new Date("2026-08-19T17:05:00Z") } } }));

function copiaOferta(cambios) { return Object.assign({}, ofertaValida, cambios); }

// ------------------------------------------------------------------------------------------------ expediente_solicitud
const eventoResumen = (n, tipo, rol) => ({ secuencia: NumberInt(n), tipo: tipo, fecha: new Date("2026-08-20T15:0" + n + ":00Z"),
                                          actor_rol: rol, detalle: "Evento de prueba número " + n + "." });
const expedienteValido = {
  id_solicitud_cambio: NumberInt(990001),
  periodo: "2026-20",
  estudiante: { codigo: "E20269999", nombre_completo: "Estudiante De Prueba" },
  curso: { codigo: "BDD201", nombre: "Diseño de Base de Datos" },
  seccion_origen: { id_seccion: NumberInt(571), codigo: "M01" },
  seccion_destino: { id_seccion: NumberInt(576), codigo: "T02" },
  motivo: { categoria: "TRABAJO", detalle: "Documento de prueba para la validación del esquema." },
  estado_referencial: "PENDIENTE",
  registrada_en: new Date("2026-08-20T15:00:00Z"),
  total_eventos: NumberInt(2),
  eventos_recientes: [eventoResumen(2, "NOTIFICACION", "SISTEMA"), eventoResumen(1, "REGISTRO", "ESTUDIANTE")],
  sincronizado_en: new Date("2026-08-20T15:05:00Z")
};
function copiaExpediente(cambios) { return Object.assign({}, expedienteValido, cambios); }

probar("E01", "expediente_solicitud", "Documento completo y coherente", true,
       () => db.expediente_solicitud.insertOne(copiaExpediente({})));
probar("E02", "expediente_solicitud", "eventos_recientes con 4 elementos (el subconjunto admite 3)", false,
       () => db.expediente_solicitud.insertOne(copiaExpediente({ id_solicitud_cambio: NumberInt(990002),
            eventos_recientes: [eventoResumen(4, "RESOLUCION", "GESTOR"), eventoResumen(3, "APORTE_ACADEMICO", "DOCENTE"),
                                eventoResumen(2, "NOTIFICACION", "SISTEMA"), eventoResumen(1, "REGISTRO", "ESTUDIANTE")] })));
probar("E03", "expediente_solicitud", "estado_referencial = 'EN_REVISION' (no existe en SQL Server)", false,
       () => db.expediente_solicitud.insertOne(copiaExpediente({ id_solicitud_cambio: NumberInt(990003), estado_referencial: "EN_REVISION" })));
probar("E04", "expediente_solicitud", "motivo sin categoria", false,
       () => db.expediente_solicitud.insertOne(copiaExpediente({ id_solicitud_cambio: NumberInt(990004),
            motivo: { detalle: "Motivo sin clasificar." } })));
probar("E05", "expediente_solicitud", "registrada_en como texto en lugar de fecha", false,
       () => db.expediente_solicitud.insertOne(copiaExpediente({ id_solicitud_cambio: NumberInt(990005), registrada_en: "2026-08-20 10:00" })));
probar("E06", "expediente_solicitud", "Agregar un cuarto evento al subconjunto con $push", false,
       () => db.expediente_solicitud.updateOne({ id_solicitud_cambio: 990001 },
            { $push: { eventos_recientes: { $each: [eventoResumen(3, "APORTE_ACADEMICO", "DOCENTE"), eventoResumen(4, "RESOLUCION", "GESTOR")] } } }));
probar("E07", "expediente_solicitud", "Agregar un evento conservando solo los 3 más recientes ($push con $slice)", true,
       () => db.expediente_solicitud.updateOne({ id_solicitud_cambio: 990001 },
            { $push: { eventos_recientes: { $each: [eventoResumen(3, "APORTE_ACADEMICO", "DOCENTE")], $position: 0, $slice: 3 } },
              $inc: { total_eventos: NumberInt(1) } }));

// ------------------------------------------------------------------------------------------------ evento_solicitud
const eventoValido = {
  id_solicitud_cambio: NumberInt(990001),
  secuencia: NumberInt(1),
  tipo: "REGISTRO",
  fecha: new Date("2026-08-20T15:00:00Z"),
  actor: { rol: "ESTUDIANTE", codigo: "E20269999" },
  detalle: "El estudiante registró la solicitud de cambio de sección.",
  canal: "PORTAL",
  adjuntos: [{ nombre: "constancia_laboral.pdf", tipo: "application/pdf", tamano_kb: NumberInt(210) }]
};
function copiaEvento(cambios) { return Object.assign({}, eventoValido, cambios); }

probar("V01", "evento_solicitud", "Evento REGISTRO con canal y adjunto", true,
       () => db.evento_solicitud.insertOne(copiaEvento({})));
probar("V02", "evento_solicitud", "Evento APORTE_ACADEMICO con otra forma (aporte del docente, sin canal ni adjuntos)", true,
       () => { const d = copiaEvento({ secuencia: NumberInt(2), tipo: "APORTE_ACADEMICO", actor: { rol: "DOCENTE", codigo: "D0001" },
                                        detalle: "El docente de la sección de origen aportó información académica.",
                                        aporte: { docente: { codigo: "D0001", nombre_completo: "Docente De Prueba" },
                                                  observacion: "No hay evaluaciones programadas esa semana." } });
               delete d.canal; delete d.adjuntos; db.evento_solicitud.insertOne(d); });
probar("V03", "evento_solicitud", "tipo = 'LLAMADA' (no está en la lista permitida)", false,
       () => db.evento_solicitud.insertOne(copiaEvento({ secuencia: NumberInt(3), tipo: "LLAMADA" })));
probar("V04", "evento_solicitud", "actor.rol = 'ADMINISTRADOR'", false,
       () => db.evento_solicitud.insertOne(copiaEvento({ secuencia: NumberInt(4), actor: { rol: "ADMINISTRADOR", codigo: "A001" } })));
probar("V05", "evento_solicitud", "Adjunto con tamano_kb = -5", false,
       () => db.evento_solicitud.insertOne(copiaEvento({ secuencia: NumberInt(5),
            adjuntos: [{ nombre: "archivo.pdf", tipo: "application/pdf", tamano_kb: NumberInt(-5) }] })));
probar("V06", "evento_solicitud", "Falta el campo obligatorio fecha", false,
       () => { const d = copiaEvento({ secuencia: NumberInt(6) }); delete d.fecha; db.evento_solicitud.insertOne(d); });
probar("V07", "evento_solicitud", "resultado = 'APROBADA CON OBSERVACIONES' (la decisión solo tiene dos valores)", false,
       () => db.evento_solicitud.insertOne(copiaEvento({ secuencia: NumberInt(7), tipo: "RESOLUCION",
            actor: { rol: "GESTOR", codigo: "G001" }, resultado: "APROBADA CON OBSERVACIONES" })));

// ------------------------------------------------------------------------------------------------ limpieza y resultado
db.oferta_seccion.deleteMany({ id_seccion: { $gte: 990000 } });
db.expediente_solicitud.deleteMany({ id_solicitud_cambio: { $gte: 990000 } });
db.evento_solicitud.deleteMany({ id_solicitud_cambio: { $gte: 990000 } });

const despues = {
  oferta_seccion: db.oferta_seccion.countDocuments({}),
  expediente_solicitud: db.expediente_solicitud.countDocuments({}),
  evento_solicitud: db.evento_solicitud.countDocuments({})
};

print("FECHA_EJECUCION: " + new Date().toISOString() + " | MongoDB " + db.version() + " | base " + db.getName());
print("RESULTADOS_JSON_INICIO");
print(JSON.stringify(resultados));
print("RESULTADOS_JSON_FIN");
resultados.forEach(r => print([r.caso, r.coleccion, r.descripcion, r.esperado, r.obtenido, r.conforme].join(" | ")));
printjson({
  casos: resultados.length,
  conformes: resultados.filter(r => r.conforme === "SI").length,
  no_conformes: resultados.filter(r => r.conforme === "NO").length,
  documentos_antes: antes,
  documentos_despues: despues
});
print(resultados.every(r => r.conforme === "SI") ? "VALIDACION_CONFORME" : "VALIDACION_CON_OBSERVACIONES");
