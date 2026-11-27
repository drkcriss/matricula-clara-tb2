// Matrícula Clara | TB2 | Demostración en MongoDB para la sustentación (3 a 4 minutos)
// Uso:  mongosh "mongodb://localhost:27017" --file demo_mongodb.js      (o copiar cada paso en mongosh / Compass)
// No deja datos nuevos: el único documento válido que inserta se elimina al final.

db = db.getSiblingDB("matricula_clara_tb2");

print("\n===== PASO 1. Las tres colecciones y su validación =====");
printjson(db.getCollectionInfos().map(c => ({ coleccion: c.name, documentos: db.getCollection(c.name).countDocuments({}),
  nivel: c.options.validationLevel, accion: c.options.validationAction })));

print("\n===== PASO 2. La misma pregunta de SQL Server (S01) en una sola lectura (M01) =====");
printjson(db.oferta_seccion.find(
  { "curso.codigo": "BDD201", estado: "ABIERTA", "vacantes_referenciales.valor": { $gt: 0 } },
  { _id: 0, codigo_seccion: 1, tipo_dictado: 1, "vacantes_referenciales.valor": 1, "bloques.dia": 1, "bloques.hora_inicio": 1 }
).sort({ "vacantes_referenciales.valor": -1 }).limit(3).toArray());

print("\n===== PASO 3. El validador rechaza un documento inválido (código 121) =====");
try {
  db.oferta_seccion.insertOne({ id_seccion: 990099, periodo: "2026-20", estado: "LLENA", cupos_reservados: 3 });
  print("Insertado: NO ESPERADO");
} catch (e) {
  print("Rechazado. Código " + e.code + ": " + e.message);
  printjson(e.errInfo.details.clausesNotSatisfied ? e.errInfo.details.clausesNotSatisfied[0].details.schemaRulesNotSatisfied
                                                   : e.errInfo.details.schemaRulesNotSatisfied);
}

print("\n===== PASO 4. Y acepta uno válido =====");
const valido = {
  id_solicitud_cambio: 990099, secuencia: 1, tipo: "REGISTRO", fecha: new Date(),
  actor: { rol: "ESTUDIANTE", codigo: "E20269999" }, detalle: "Documento de demostración.", canal: "PORTAL"
};
db.evento_solicitud.deleteMany({ id_solicitud_cambio: 990099 });      // por si quedó de una ejecución interrumpida
printjson(db.evento_solicitud.insertOne(valido));
printjson(db.evento_solicitud.deleteOne({ id_solicitud_cambio: 990099 }));

print("\n===== PASO 5. Patrón de subconjunto: historial completo y los 3 eventos del expediente (M07) =====");
printjson(db.evento_solicitud.find({ id_solicitud_cambio: 741 }, { _id: 0, secuencia: 1, tipo: 1, "actor.rol": 1 }).sort({ secuencia: 1 }).toArray());
printjson(db.expediente_solicitud.findOne({ id_solicitud_cambio: 741 },
  { _id: 0, estado_referencial: 1, total_eventos: 1, "eventos_recientes.secuencia": 1, "eventos_recientes.tipo": 1 }));

print("\n===== PASO 6. Agregación: motivos y aprobación (M06) =====");
printjson(db.expediente_solicitud.aggregate([
  { $match: { estado_referencial: { $in: ["APROBADA", "RECHAZADA"] } } },
  { $group: { _id: "$motivo.categoria", resueltas: { $sum: 1 },
              aprobadas: { $sum: { $cond: [{ $eq: ["$estado_referencial", "APROBADA"] }, 1, 0] } } } },
  { $sort: { resueltas: -1 } }
]).toArray());
