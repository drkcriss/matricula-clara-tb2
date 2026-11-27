// Matrícula Clara | TB2 | Verificación del entorno de MongoDB (evidencia de la sección 4.1.2 del informe).
// Uso: mongosh "mongodb://localhost:27017" --quiet --file 05_verificar_entorno.js
// Solo lee: identifica el servidor y resume las colecciones de la base matricula_clara_tb2.
const base = db.getSiblingDB("matricula_clara_tb2");
const estado = base.serverStatus();

print("Servidor MongoDB : " + base.version() + " (motor " + estado.storageEngine.name + ")");
print("Cliente mongosh  : " + version());
print("Base de datos    : " + base.getName());
print("Fecha (Lima)     : " + new Date().toLocaleString("sv-SE", { timeZone: "America/Lima" }));
print("");

const resumen = base.getCollectionInfos()
    .sort((a, b) => a.name.localeCompare(b.name))
    .map(c => ({
        coleccion: c.name,
        validador: JSON.stringify(c.options.validator || {}).includes("$jsonSchema") ? "$jsonSchema" : "sin validador",
        nivel: c.options.validationLevel,
        accion: c.options.validationAction,
        documentos: base.getCollection(c.name).countDocuments({}),
        indices: base.getCollection(c.name).getIndexes().length
    }));
console.table(resumen);
print("Total de documentos: " + resumen.reduce((s, c) => s + c.documentos, 0));
