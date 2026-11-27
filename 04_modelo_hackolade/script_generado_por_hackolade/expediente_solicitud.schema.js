use matricula_clara_tb2;

db.createCollection("expediente_solicitud.schema", {
    "capped": false,
    "validator": {
        "$jsonSchema": {
            "bsonType": "object",
            "title": "expediente_solicitud",
            "description": "Seguimiento de una solicitud de cambio: datos de contexto y los tres eventos más recientes",
            "properties": {
                "_id": {
                    "bsonType": "objectId"
                },
                "id_solicitud_cambio": {
                    "bsonType": "int",
                    "description": "solicitud_cambio.id_solicitud_cambio en SQL Server",
                    "minimum": 1
                },
                "periodo": {
                    "bsonType": "string",
                    "pattern": "^[0-9]{4}-[0-9]{2}$"
                },
                "estudiante": {
                    "bsonType": "object",
                    "properties": {
                        "codigo": {
                            "bsonType": "string",
                            "pattern": "^E[0-9]{8}$"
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
                "curso": {
                    "bsonType": "object",
                    "properties": {
                        "codigo": {
                            "bsonType": "string",
                            "pattern": "^[A-Z]{3}[0-9]{3}$"
                        },
                        "nombre": {
                            "bsonType": "string",
                            "maxLength": 150,
                            "minLength": 3
                        }
                    },
                    "additionalProperties": false,
                    "required": [
                        "codigo",
                        "nombre"
                    ]
                },
                "seccion_origen": {
                    "bsonType": "object",
                    "properties": {
                        "id_seccion": {
                            "bsonType": "int",
                            "minimum": 1
                        },
                        "codigo": {
                            "bsonType": "string",
                            "pattern": "^[A-Z][A-Z0-9][0-9]$"
                        }
                    },
                    "additionalProperties": false,
                    "required": [
                        "id_seccion",
                        "codigo"
                    ]
                },
                "seccion_destino": {
                    "bsonType": "object",
                    "properties": {
                        "id_seccion": {
                            "bsonType": "int",
                            "minimum": 1
                        },
                        "codigo": {
                            "bsonType": "string",
                            "pattern": "^[A-Z][A-Z0-9][0-9]$"
                        }
                    },
                    "additionalProperties": false,
                    "required": [
                        "id_seccion",
                        "codigo"
                    ]
                },
                "motivo": {
                    "bsonType": "object",
                    "properties": {
                        "categoria": {
                            "bsonType": "string",
                            "enum": [
                                "TRABAJO",
                                "TRASLADO",
                                "SALUD",
                                "FAMILIAR",
                                "PREFERENCIA_HORARIO",
                                "GRUPO_DE_ESTUDIO",
                                "MODALIDAD",
                                "OTRO"
                            ]
                        },
                        "detalle": {
                            "bsonType": "string",
                            "maxLength": 500,
                            "minLength": 5
                        }
                    },
                    "additionalProperties": false,
                    "required": [
                        "categoria",
                        "detalle"
                    ]
                },
                "estado_referencial": {
                    "bsonType": "string",
                    "description": "Copia del estado de SQL Server; la decisión se registra allá",
                    "enum": [
                        "PENDIENTE",
                        "APROBADA",
                        "RECHAZADA",
                        "CANCELADA"
                    ]
                },
                "registrada_en": {
                    "bsonType": "date"
                },
                "resuelta_en": {
                    "bsonType": "date"
                },
                "gestor_resolucion": {
                    "bsonType": "object",
                    "properties": {
                        "codigo": {
                            "bsonType": "string",
                            "pattern": "^G[0-9]{3}$"
                        }
                    },
                    "additionalProperties": false,
                    "required": [
                        "codigo"
                    ]
                },
                "total_eventos": {
                    "bsonType": "int",
                    "minimum": 1
                },
                "eventos_recientes": {
                    "bsonType": "array",
                    "description": "Subconjunto: como máximo los tres eventos más recientes; el historial completo está en evento_solicitud",
                    "additionalItems": true,
                    "items": {
                        "bsonType": "object",
                        "properties": {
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
                            "actor_rol": {
                                "bsonType": "string",
                                "enum": [
                                    "ESTUDIANTE",
                                    "DOCENTE",
                                    "GESTOR",
                                    "SISTEMA"
                                ]
                            },
                            "detalle": {
                                "bsonType": "string",
                                "maxLength": 600,
                                "minLength": 5
                            }
                        },
                        "additionalProperties": false,
                        "required": [
                            "secuencia",
                            "tipo",
                            "fecha",
                            "actor_rol",
                            "detalle"
                        ]
                    },
                    "maxItems": 3,
                    "minItems": 1
                },
                "sincronizado_en": {
                    "bsonType": "date"
                }
            },
            "additionalProperties": false,
            "required": [
                "id_solicitud_cambio",
                "periodo",
                "estudiante",
                "curso",
                "seccion_origen",
                "seccion_destino",
                "motivo",
                "estado_referencial",
                "registrada_en",
                "total_eventos",
                "eventos_recientes",
                "sincronizado_en"
            ]
        }
    },
    "validationLevel": "strict",
    "validationAction": "error"
});