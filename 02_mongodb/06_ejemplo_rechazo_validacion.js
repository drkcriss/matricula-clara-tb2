// Matrícula Clara | TB2 | Ejemplo de rechazo por validación de esquema (evidencia de la sección 3.4.2 del informe).
// Uso: mongosh "mongodb://localhost:27017" --quiet --file 06_ejemplo_rechazo_validacion.js
// Intenta insertar un evento inválido. El validador lo rechaza, así que la colección no cambia.
const base = db.getSiblingDB("matricula_clara_tb2");
const antes = base.evento_solicitud.countDocuments({});
const invalido = { id_solicitud_cambio: 1, secuencia: 99, tipo: "LLAMADA", fecha: new Date(),
                   actor: { rol: "GESTOR", codigo: "G001" }, detalle: "Evento de prueba con un tipo no permitido" };

print("Intento  : insertOne() en evento_solicitud con tipo = 'LLAMADA' (no está en la lista permitida)");
try {
    base.evento_solicitud.insertOne(invalido);
    print("Resultado: INSERTADO (no esperado)");
} catch (e) {
    const regla = e.errInfo.details.schemaRulesNotSatisfied[0].propertiesNotSatisfied[0];
    print("Resultado: RECHAZADO. Código " + e.code + ": " + e.message);
    print("Campo    : " + regla.propertyName);
    print("Regla    : " + regla.details[0].operatorName + " " + JSON.stringify(regla.details[0].specifiedAs.enum));
    print("Motivo   : " + regla.details[0].reason + " (valor recibido: '" + regla.details[0].consideredValue + "')");
}
print("Documentos en evento_solicitud antes y después: " + antes + " / " + base.evento_solicitud.countDocuments({}));
