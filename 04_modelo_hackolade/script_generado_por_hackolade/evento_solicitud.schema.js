use matricula_clara_tb2;

db.createCollection("evento_solicitud.schema", {
    "capped": false,
    "validator": {
        "$jsonSchema": {
            "bsonType": "object",
            "title": "evento_solicitud",
            "description": "Un evento del seguimiento de una solicitud. Los campos opcionales dependen del tipo de evento",
            "properties": {
                "_id": {
                    "bsonType": "objectId"
                },
                "id_solicitud_cambio": {
                    "bsonType": "int",
                    "description": "Referencia a expediente_solicitud.id_solicitud_cambio",
                    "minimum": 1
                },
                "secuencia": {
                    "bsonType": "int",
                    "minimum": 1
                },
                "tipo": {
                    "bsonType": "string",
                    "enum": [
                        "REGISTRO",
                        "NOTIFICACION",
                        "APORTE_ACADEMICO",
                        "RESOLUCION",
                        "CANCELACION"
                    ]
                },
                "fecha": {
                    "bsonType": "date"
                },
                "actor": {
                    "bsonType": "object",
                    "properties": {
                        "rol": {
                            "bsonType": "string",
                            "enum": [
                                "ESTUDIANTE",
                                "DOCENTE",
                                "GESTOR",
                                "SISTEMA"
                            ]
                        },
                        "codigo": {
                            "bsonType": "string",
                            "maxLength": 20,
                            "minLength": 4
                        }
                    },
                    "additionalProperties": false,
                    "required": [
                        "rol",
                        "codigo"
                    ]
                },
                "detalle": {
                    "bsonType": "string",
                    "maxLength": 600,
                    "minLength": 5
                },
                "canal": {
                    "bsonType": "string",
                    "enum": [
                        "PORTAL",
                        "CORREO"
                    ]
                },
                "adjuntos": {
                    "bsonType": "array",
                    "additionalItems": true,
                    "items": {
                        "bsonType": "object",
                        "properties": {
                            "nombre": {
                                "bsonType": "string",
                                "maxLength": 120,
                                "minLength": 3
                            },
                            "tipo": {
                                "bsonType": "string",
                                "enum": [
                                    "application/pdf",
                                    "image/png",
                                    "image/jpeg"
                                ]
                            },
                            "tamano_kb": {
                                "bsonType": "int",
                                "maximum": 10240,
                                "minimum": 1
                            }
                        },
                        "additionalProperties": false,
                        "required": [
                            "nombre",
                            "tipo",
                            "tamano_kb"
                        ]
                    },
                    "maxItems": 5,
                    "minItems": 1
                },
                "aporte": {
                    "bsonType": "object",
                    "description": "Solo en eventos APORTE_ACADEMICO: información del docente, que no decide la solicitud",
                    "properties": {
                        "docente": {
                            "bsonType": "object",
                            "properties": {
                                "codigo": {
                                    "bsonType": "string",
                                    "pattern": "^D[0-9]{4}$"
                                },
                                "nombre_completo": {
                                    "bsonType": "string",
                                    "maxLength": 181,
                                    "minLength": 3
                                }
                            },
                            "additionalProperties": false,
                            "required": [
                                "codigo",
                                "nombre_completo"
                            ]
                        },
                        "observacion": {
                            "bsonType": "string",
                            "maxLength": 600,
                            "minLength": 5
                        }
                    },
                    "additionalProperties": false,
                    "required": [
                        "docente",
                        "observacion"
                    ]
                },
                "resultado": {
                    "bsonType": "string",
                    "enum": [
                        "APROBADA",
                        "RECHAZADA"
                    ]
                }
            },
            "additionalProperties": false,
            "required": [
                "id_solicitud_cambio",
                "secuencia",
                "tipo",
                "fecha",
                "actor",
                "detalle"
            ]
        }
    },
    "validationLevel": "strict",
    "validationAction": "error"
});