// Matrícula Clara | TB2 | Exporta desde MongoDB los validadores y un documento de ejemplo de cada colección.
// Sirve como insumo para Hackolade (ingeniería inversa desde JSON Schema o desde documentos JSON) y como
// respaldo de lo que la base aplica realmente.
// Uso:  mongosh "mongodb://localhost:27017" --quiet --file exportar_esquemas.js

db = db.getSiblingDB("matricula_clara_tb2");
const fs = require("fs");
const path = require("path");
const destino = path.join(__dirname, "esquemas_exportados");
fs.mkdirSync(destino, { recursive: true });

// Convierte el $jsonSchema de MongoDB (bsonType) a JSON Schema estándar (type), que es lo que lee Hackolade.
function aEstandar(nodo) {
  if (Array.isArray(nodo)) return nodo.map(aEstandar);
  if (!nodo || typeof nodo !== "object") return nodo;
  const salida = {};
  for (const [clave, valor] of Object.entries(nodo)) {
    if (clave === "bsonType") {
      const mapa = { int: "integer", long: "integer", double: "number", decimal: "number", bool: "boolean",
                     string: "string", object: "object", array: "array", date: "string", objectId: "string" };
      const tipos = (Array.isArray(valor) ? valor : [valor]).map(t => mapa[t] || t);
      salida.type = [...new Set(tipos.map(t => (t === "integer" && tipos.includes("number")) ? "number" : t))];
      if (salida.type.length === 1) salida.type = salida.type[0];
      if (valor === "date") salida.format = "date-time";
      if (valor === "objectId") salida.pattern = "^[0-9a-fA-F]{24}$";
    } else {
      salida[clave] = aEstandar(valor);
    }
  }
  return salida;
}

const resumen = [];
db.getCollectionInfos().sort((a, b) => a.name.localeCompare(b.name)).forEach(info => {
  const validador = info.options.validator;
  const esquemaMongo = validador.$jsonSchema || validador.$and.find(c => c.$jsonSchema).$jsonSchema;
  fs.writeFileSync(path.join(destino, info.name + ".validador_mongodb.json"), EJSON.stringify(validador, null, 2));
  const estandar = Object.assign({ $schema: "http://json-schema.org/draft-04/schema#" }, aEstandar(esquemaMongo));
  fs.writeFileSync(path.join(destino, info.name + ".schema.json"), JSON.stringify(estandar, null, 2));
  const ejemplo = db.getCollection(info.name).findOne({}, { _id: 0 });
  fs.writeFileSync(path.join(destino, info.name + ".documento_ejemplo.json"), EJSON.stringify(ejemplo, null, 2, { relaxed: true }));
  resumen.push({ coleccion: info.name, propiedades: Object.keys(esquemaMongo.properties).length,
                 obligatorias: esquemaMongo.required.length });
});
printjson(resumen);
print("ESQUEMAS_EXPORTADOS en " + destino);
