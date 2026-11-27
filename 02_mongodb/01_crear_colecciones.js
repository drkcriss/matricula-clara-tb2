// Matrícula Clara | TB2 | Diseño de Base de Datos (1ASI0400) | NRC 16713
// Script 01 (MongoDB): crea la base matricula_clara_tb2 y sus tres colecciones con validación $jsonSchema.
//
//   oferta_seccion ........ vista de lectura de la oferta de una sección (patrón de documento embebido).
//   expediente_solicitud .. seguimiento de una solicitud de cambio con sus tres eventos más recientes (patrón de subconjunto).
//   evento_solicitud ...... historial completo de eventos de cada solicitud (referencia por id_solicitud_cambio).
//
// SQL Server sigue siendo la fuente de verdad de cupos, inscripciones y decisiones. Aquí solo hay copias de lectura
// y el seguimiento flexible de cada solicitud. Los campos id_seccion e id_solicitud_cambio enlazan con SQL Server.
//
// Uso:  mongosh "mongodb://localhost:27017" --file 01_crear_colecciones.js
// El script elimina y vuelve a crear las tres colecciones de ESTA base de desarrollo.

db = db.getSiblingDB("matricula_clara_tb2");

const HORA = "^([01][0-9]|2[0-3]):[0-5][0-9]$";
const CODIGO_CURSO = "^[A-Z]{3}[0-9]{3}$";
const CODIGO_SECCION = "^[A-Z][A-Z0-9][0-9]$";

// ------------------------------------------------------------------------------------------------
// 1. oferta_seccion
// ------------------------------------------------------------------------------------------------
const esquemaOferta = {
  bsonType: "object",
  title: "oferta_seccion",
  description: "Oferta de una sección en un periodo: curso, docentes y bloques embebidos",
  required: ["id_seccion", "periodo", "curso", "codigo_seccion", "tipo_dictado", "estado", "capacidad",
             "vacantes_referenciales", "docentes", "bloques", "gestor_responsable", "planes"],
  additionalProperties: false,
  properties: {
    _id: { bsonType: "objectId" },
    id_seccion: { bsonType: "int", minimum: 1, description: "seccion.id_seccion en SQL Server" },
    periodo: { bsonType: "string", pattern: "^[0-9]{4}-[0-9]{2}$" },
    curso: {
      bsonType: "object",
      required: ["codigo", "nombre", "creditos"],
      additionalProperties: false,
      properties: {
        codigo: { bsonType: "string", pattern: CODIGO_CURSO },
        nombre: { bsonType: "string", minLength: 3, maxLength: 150 },
        creditos: { bsonType: ["int", "double"], minimum: 0.5, maximum: 12 }
      }
    },
    codigo_seccion: { bsonType: "string", pattern: CODIGO_SECCION },
    tipo_dictado: { enum: ["SINCRONA", "ASINCRONA", "MIXTA"] },
    estado: { enum: ["BORRADOR", "ABIERTA", "CERRADA"] },
    capacidad: { bsonType: "int", minimum: 1 },
    vacantes_referenciales: {
      bsonType: "object",
      description: "Copia informativa: no reserva vacantes; el cupo se confirma en SQL Server",
      required: ["valor", "actualizado_en"],
      additionalProperties: false,
      properties: {
        valor: { bsonType: "int", minimum: 0 },
        actualizado_en: { bsonType: "date" }
      }
    },
    docentes: {
      bsonType: "array",
      maxItems: 4,
      items: {
        bsonType: "object",
        required: ["codigo", "nombre_completo"],
        additionalProperties: false,
        properties: {
          codigo: { bsonType: "string", pattern: "^D[0-9]{4}$" },
          nombre_completo: { bsonType: "string", minLength: 3, maxLength: 181 }
        }
      }
    },
    bloques: {
      bsonType: "array",
      maxItems: 7,
      items: {
        bsonType: "object",
        required: ["dia_semana", "dia", "hora_inicio", "hora_fin"],
        additionalProperties: false,
        properties: {
          dia_semana: { bsonType: "int", minimum: 1, maximum: 7 },
          dia: { enum: ["lunes", "martes", "miércoles", "jueves", "viernes", "sábado", "domingo"] },
          hora_inicio: { bsonType: "string", pattern: HORA },
          hora_fin: { bsonType: "string", pattern: HORA }
        }
      }
    },
    turno: { enum: ["MAÑANA", "TARDE", "NOCHE"] },
    gestor_responsable: {
      bsonType: "object",
      required: ["codigo", "nombre_completo"],
      additionalProperties: false,
      properties: {
        codigo: { bsonType: "string", pattern: "^G[0-9]{3}$" },
        nombre_completo: { bsonType: "string", minLength: 3, maxLength: 181 }
      }
    },
    planes: {
      bsonType: "array",
      minItems: 1,
      items: {
        bsonType: "object",
        required: ["plan", "ciclo_sugerido", "es_obligatorio", "prerrequisitos"],
        additionalProperties: false,
        properties: {
          plan: { bsonType: "string", pattern: "^[A-Z]{3}-[0-9]{4}$" },
          ciclo_sugerido: { bsonType: "int", minimum: 1, maximum: 14 },
          es_obligatorio: { bsonType: "bool" },
          prerrequisitos: {
            bsonType: "array",
            uniqueItems: true,
            items: { bsonType: "string", pattern: CODIGO_CURSO }
          }
        }
      }
    },
    actividades_en_vivo: {
      bsonType: "object",
      description: "Solo en secciones MIXTA",
      required: ["frecuencia", "asistencia_obligatoria"],
      additionalProperties: false,
      properties: {
        frecuencia: { enum: ["SEMANAL", "QUINCENAL"] },
        asistencia_obligatoria: { bsonType: "bool" }
      }
    },
    observaciones: { bsonType: "string", maxLength: 300 }
  }
};

db.oferta_seccion.drop();
db.createCollection("oferta_seccion", {
  validator: {
    $and: [
      { $jsonSchema: esquemaOferta },
      // Regla entre dos campos, que JSON Schema no puede expresar: las vacantes mostradas no superan la capacidad.
      { $expr: { $lte: ["$vacantes_referenciales.valor", "$capacidad"] } }
    ]
  },
  validationLevel: "strict",
  validationAction: "error"
});
db.oferta_seccion.createIndex({ id_seccion: 1 }, { unique: true, name: "ux_oferta_id_seccion" });
db.oferta_seccion.createIndex({ "curso.codigo": 1, estado: 1 }, { name: "ix_oferta_curso_estado" });
db.oferta_seccion.createIndex({ "bloques.dia_semana": 1, "bloques.hora_inicio": 1 }, { name: "ix_oferta_bloques" });

// ------------------------------------------------------------------------------------------------
// 2. expediente_solicitud
// ------------------------------------------------------------------------------------------------
const TIPOS_EVENTO = ["REGISTRO", "NOTIFICACION", "APORTE_ACADEMICO", "RESOLUCION", "CANCELACION"];
const ROLES = ["ESTUDIANTE", "DOCENTE", "GESTOR", "SISTEMA"];

const esquemaExpediente = {
  bsonType: "object",
  title: "expediente_solicitud",
  description: "Seguimiento de una solicitud de cambio: datos de contexto y los tres eventos más recientes",
  required: ["id_solicitud_cambio", "periodo", "estudiante", "curso", "seccion_origen", "seccion_destino", "motivo",
             "estado_referencial", "registrada_en", "total_eventos", "eventos_recientes", "sincronizado_en"],
  additionalProperties: false,
  properties: {
    _id: { bsonType: "objectId" },
    id_solicitud_cambio: { bsonType: "int", minimum: 1, description: "solicitud_cambio.id_solicitud_cambio en SQL Server" },
    periodo: { bsonType: "string", pattern: "^[0-9]{4}-[0-9]{2}$" },
    estudiante: {
      bsonType: "object",
      required: ["codigo", "nombre_completo"],
      additionalProperties: false,
      properties: {
        codigo: { bsonType: "string", pattern: "^E[0-9]{8}$" },
        nombre_completo: { bsonType: "string", minLength: 3, maxLength: 181 }
      }
    },
    curso: {
      bsonType: "object",
      required: ["codigo", "nombre"],
      additionalProperties: false,
      properties: {
        codigo: { bsonType: "string", pattern: CODIGO_CURSO },
        nombre: { bsonType: "string", minLength: 3, maxLength: 150 }
      }
    },
    seccion_origen: {
      bsonType: "object",
      required: ["id_seccion", "codigo"],
      additionalProperties: false,
      properties: { id_seccion: { bsonType: "int", minimum: 1 }, codigo: { bsonType: "string", pattern: CODIGO_SECCION } }
    },
    seccion_destino: {
      bsonType: "object",
      required: ["id_seccion", "codigo"],
      additionalProperties: false,
      properties: { id_seccion: { bsonType: "int", minimum: 1 }, codigo: { bsonType: "string", pattern: CODIGO_SECCION } }
    },
    motivo: {
      bsonType: "object",
      required: ["categoria", "detalle"],
      additionalProperties: false,
      properties: {
        categoria: { enum: ["TRABAJO", "TRASLADO", "SALUD", "FAMILIAR", "PREFERENCIA_HORARIO", "GRUPO_DE_ESTUDIO", "MODALIDAD", "OTRO"] },
        detalle: { bsonType: "string", minLength: 5, maxLength: 500 }
      }
    },
    estado_referencial: {
      enum: ["PENDIENTE", "APROBADA", "RECHAZADA", "CANCELADA"],
      description: "Copia del estado de SQL Server; la decisión se registra allá"
    },
    registrada_en: { bsonType: "date" },
    resuelta_en: { bsonType: "date" },
    gestor_resolucion: {
      bsonType: "object",
      required: ["codigo"],
      additionalProperties: false,
      properties: { codigo: { bsonType: "string", pattern: "^G[0-9]{3}$" } }
    },
    total_eventos: { bsonType: "int", minimum: 1 },
    eventos_recientes: {
      bsonType: "array",
      description: "Subconjunto: como máximo los tres eventos más recientes; el historial completo está en evento_solicitud",
      minItems: 1,
      maxItems: 3,
      items: {
        bsonType: "object",
        required: ["secuencia", "tipo", "fecha", "actor_rol", "detalle"],
        additionalProperties: false,
        properties: {
          secuencia: { bsonType: "int", minimum: 1 },
          tipo: { enum: TIPOS_EVENTO },
          fecha: { bsonType: "date" },
          actor_rol: { enum: ROLES },
          detalle: { bsonType: "string", minLength: 5, maxLength: 600 }
        }
      }
    },
    sincronizado_en: { bsonType: "date" }
  }
};

db.expediente_solicitud.drop();
db.createCollection("expediente_solicitud", {
  validator: { $jsonSchema: esquemaExpediente },
  validationLevel: "strict",
  validationAction: "error"
});
db.expediente_solicitud.createIndex({ id_solicitud_cambio: 1 }, { unique: true, name: "ux_expediente_id_solicitud" });
db.expediente_solicitud.createIndex({ estado_referencial: 1, registrada_en: 1 }, { name: "ix_expediente_estado_fecha" });
db.expediente_solicitud.createIndex({ "estudiante.codigo": 1 }, { name: "ix_expediente_estudiante" });

// ------------------------------------------------------------------------------------------------
// 3. evento_solicitud
// ------------------------------------------------------------------------------------------------
const esquemaEvento = {
  bsonType: "object",
  title: "evento_solicitud",
  description: "Un evento del seguimiento de una solicitud. Los campos opcionales dependen del tipo de evento",
  required: ["id_solicitud_cambio", "secuencia", "tipo", "fecha", "actor", "detalle"],
  additionalProperties: false,
  properties: {
    _id: { bsonType: "objectId" },
    id_solicitud_cambio: { bsonType: "int", minimum: 1, description: "Referencia a expediente_solicitud.id_solicitud_cambio" },
    secuencia: { bsonType: "int", minimum: 1 },
    tipo: { enum: TIPOS_EVENTO },
    fecha: { bsonType: "date" },
    actor: {
      bsonType: "object",
      required: ["rol", "codigo"],
      additionalProperties: false,
      properties: {
        rol: { enum: ROLES },
        codigo: { bsonType: "string", minLength: 4, maxLength: 20 }
      }
    },
    detalle: { bsonType: "string", minLength: 5, maxLength: 600 },
    canal: { enum: ["PORTAL", "CORREO"] },
    adjuntos: {
      bsonType: "array",
      minItems: 1,
      maxItems: 5,
      items: {
        bsonType: "object",
        required: ["nombre", "tipo", "tamano_kb"],
        additionalProperties: false,
        properties: {
          nombre: { bsonType: "string", minLength: 3, maxLength: 120 },
          tipo: { enum: ["application/pdf", "image/png", "image/jpeg"] },
          tamano_kb: { bsonType: "int", minimum: 1, maximum: 10240 }
        }
      }
    },
    aporte: {
      bsonType: "object",
      description: "Solo en eventos APORTE_ACADEMICO: información del docente, que no decide la solicitud",
      required: ["docente", "observacion"],
      additionalProperties: false,
      properties: {
        docente: {
          bsonType: "object",
          required: ["codigo", "nombre_completo"],
          additionalProperties: false,
          properties: {
            codigo: { bsonType: "string", pattern: "^D[0-9]{4}$" },
            nombre_completo: { bsonType: "string", minLength: 3, maxLength: 181 }
          }
        },
        observacion: { bsonType: "string", minLength: 5, maxLength: 600 }
      }
    },
    resultado: { enum: ["APROBADA", "RECHAZADA"] }
  }
};

db.evento_solicitud.drop();
db.createCollection("evento_solicitud", {
  validator: { $jsonSchema: esquemaEvento },
  validationLevel: "strict",
  validationAction: "error"
});
db.evento_solicitud.createIndex({ id_solicitud_cambio: 1, secuencia: 1 }, { unique: true, name: "ux_evento_solicitud_secuencia" });
db.evento_solicitud.createIndex({ tipo: 1, fecha: -1 }, { name: "ix_evento_tipo_fecha" });

// ------------------------------------------------------------------------------------------------
// Resumen de lo creado
// ------------------------------------------------------------------------------------------------
const resumen = db.getCollectionInfos().map(c => ({
  coleccion: c.name,
  usa_jsonSchema: JSON.stringify(c.options.validator || {}).includes("$jsonSchema"),
  nivel: c.options.validationLevel,
  accion: c.options.validationAction,
  indices: db.getCollection(c.name).getIndexes().map(i => i.name).join(", ")
})).sort((a, b) => a.coleccion.localeCompare(b.coleccion));
print("BASE: " + db.getName() + " | MongoDB " + db.version());
printjson(resumen);
print("COLECCIONES_CREADAS");
