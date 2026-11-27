// Matrícula Clara | TB2 | Diseño de Base de Datos (1ASI0400) | NRC 16713
// Script 02 (MongoDB): carga los datos sintéticos de las tres colecciones desde la carpeta datos/.
// Los documentos se derivan de los mismos datos cargados en SQL Server (03_fuentes/generar_datos.py), por eso
// id_seccion e id_solicitud_cambio coinciden con los de la base relacional. Fecha de corte: 2026-08-19 12:00 (Lima).
// Las fechas se guardan como Date en UTC (Lima = UTC-5).
//
// Uso:  mongosh "mongodb://localhost:27017" --file 02_cargar_datos.js
// Requisito: haber ejecutado 01_crear_colecciones.js. Cada documento pasa por el validador de su colección.

db = db.getSiblingDB("matricula_clara_tb2");

const fs = require("fs");
const path = require("path");

function cargar(coleccion) {
  const archivo = path.join(__dirname, "datos", coleccion + ".json");
  const documentos = EJSON.parse(fs.readFileSync(archivo, "utf8"));
  db.getCollection(coleccion).deleteMany({});
  const r = db.getCollection(coleccion).insertMany(documentos, { ordered: true });
  return { coleccion: coleccion, leidos: documentos.length, insertados: Object.keys(r.insertedIds).length,
           en_la_coleccion: db.getCollection(coleccion).countDocuments({}) };
}

const resultado = ["oferta_seccion", "expediente_solicitud", "evento_solicitud"].map(cargar);
printjson(resultado);

// Comprobaciones de coherencia entre colecciones.
const sinExpediente = db.evento_solicitud.aggregate([
  { $group: { _id: "$id_solicitud_cambio", eventos: { $sum: 1 } } },
  { $lookup: { from: "expediente_solicitud", localField: "_id", foreignField: "id_solicitud_cambio", as: "exp" } },
  { $match: { $or: [{ exp: { $size: 0 } }, { $expr: { $ne: ["$eventos", { $arrayElemAt: ["$exp.total_eventos", 0] }] } }] } },
  { $count: "n" }
]).toArray();
printjson({
  eventos_sin_expediente_o_con_total_distinto: sinExpediente.length === 0 ? 0 : sinExpediente[0].n,
  expedientes_por_estado: db.expediente_solicitud.aggregate([
    { $group: { _id: "$estado_referencial", n: { $sum: 1 } } }, { $sort: { _id: 1 } }
  ]).toArray(),
  secciones_por_estado: db.oferta_seccion.aggregate([
    { $group: { _id: "$estado", n: { $sum: 1 } } }, { $sort: { _id: 1 } }
  ]).toArray()
});
print(resultado.every(r => r.leidos === r.en_la_coleccion) ? "CARGA_COMPLETA" : "CARGA_INCOMPLETA");
