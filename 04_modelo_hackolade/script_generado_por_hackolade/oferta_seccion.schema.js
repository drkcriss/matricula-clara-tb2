use matricula_clara_tb2;

db.createCollection("oferta_seccion.schema", {
    "capped": false,
    "validator": {
        "$jsonSchema": {
            "bsonType": "object",
            "title": "oferta_seccion",
            "description": "Oferta de una sección en un periodo: curso, docentes y bloques embebidos",
            "properties": {
                "_id": {
                    "bsonType": "objectId"
                },
                "id_seccion": {
                    "bsonType": "int",
                    "description": "seccion.id_seccion en SQL Server",
                    "minimum": 1
                },
                "periodo": {
                    "bsonType": "string",
                    "pattern": "^[0-9]{4}-[0-9]{2}$"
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
                        },
                        "creditos": {
                            "bsonType": "double",
                            "maximum": 12,
                            "minimum": 0.5
                        }
                    },
                    "additionalProperties": false,
                    "required": [
                        "codigo",
                        "nombre",
                        "creditos"
                    ]
                },
                "codigo_seccion": {
                    "bsonType": "string",
                    "pattern": "^[A-Z][A-Z0-9][0-9]$"
                },
                "tipo_dictado": {
                    "bsonType": "string",
                    "enum": [
                        "SINCRONA",
                        "ASINCRONA",
                        "MIXTA"
                    ]
                },
                "estado": {
                    "bsonType": "string",
                    "enum": [
                        "BORRADOR",
                        "ABIERTA",
                        "CERRADA"
                    ]
                },
                "capacidad": {
                    "bsonType": "int",
                    "minimum": 1
                },
                "vacantes_referenciales": {
                    "bsonType": "object",
                    "description": "Copia informativa: no reserva vacantes; el cupo se confirma en SQL Server",
                    "properties": {
                        "valor": {
                            "bsonType": "int",
                            "minimum": 0
                        },
                        "actualizado_en": {
                            "bsonType": "date"
                        }
                    },
                    "additionalProperties": false,
                    "required": [
                        "valor",
                        "actualizado_en"
                    ]
                },
                "docentes": {
                    "bsonType": "array",
                    "additionalItems": true,
                    "items": {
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
                    "maxItems": 4
                },
                "bloques": {
                    "bsonType": "array",
                    "additionalItems": true,
                    "items": {
                        "bsonType": "object",
                        "properties": {
                            "dia_semana": {
                                "bsonType": "int",
                                "maximum": 7,
                                "minimum": 1
                            },
                            "dia": {
                                "bsonType": "string",
                                "enum": [
                                    "lunes",
                                    "martes",
                                    "miércoles",
                                    "jueves",
                                    "viernes",
                                    "sábado",
                                    "domingo"
                                ]
                            },
                            "hora_inicio": {
                                "bsonType": "string",
                                "pattern": "^([01][0-9]|2[0-3]):[0-5][0-9]$"
                            },
                            "hora_fin": {
                                "bsonType": "string",
                                "pattern": "^([01][0-9]|2[0-3]):[0-5][0-9]$"
                            }
                        },
                        "additionalProperties": false,
                        "required": [
                            "dia_semana",
                            "dia",
                            "hora_inicio",
                            "hora_fin"
                        ]
                    },
                    "maxItems": 7
                },
                "turno": {
                    "bsonType": "string",
                    "enum": [
                        "MAÑANA",
                        "TARDE",
                        "NOCHE"
                    ]
                },
                "gestor_responsable": {
                    "bsonType": "object",
                    "properties": {
                        "codigo": {
                            "bsonType": "string",
                            "pattern": "^G[0-9]{3}$"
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
                "planes": {
                    "bsonType": "array",
                    "additionalItems": true,
                    "items": {
                        "bsonType": "object",
                        "properties": {
                            "plan": {
                                "bsonType": "string",
                                "pattern": "^[A-Z]{3}-[0-9]{4}$"
                            },
                            "ciclo_sugerido": {
                                "bsonType": "int",
                                "maximum": 14,
                                "minimum": 1
                            },
                            "es_obligatorio": {
                                "bsonType": "bool"
                            },
                            "prerrequisitos": {
                                "bsonType": "array",
                                "additionalItems": true,
                                "items": {
                                    "bsonType": "string",
                                    "pattern": "^[A-Z]{3}[0-9]{3}$"
                                },
                                "uniqueItems": true
                            }
                        },
                        "additionalProperties": false,
                        "required": [
                            "plan",
                            "ciclo_sugerido",
                            "es_obligatorio",
                            "prerrequisitos"
                        ]
                    },
                    "minItems": 1
                },
                "actividades_en_vivo": {
                    "bsonType": "object",
                    "description": "Solo en secciones MIXTA",
                    "properties": {
                        "frecuencia": {
                            "bsonType": "string",
                            "enum": [
                                "SEMANAL",
                                "QUINCENAL"
                            ]
                        },
                        "asistencia_obligatoria": {
                            "bsonType": "bool"
                        }
                    },
                    "additionalProperties": false,
                    "required": [
                        "frecuencia",
                        "asistencia_obligatoria"
                    ]
                },
                "observaciones": {
                    "bsonType": "string",
                    "maxLength": 300
                }
            },
            "additionalProperties": false,
            "required": [
                "id_seccion",
                "periodo",
                "curso",
                "codigo_seccion",
                "tipo_dictado",
                "estado",
                "capacidad",
                "vacantes_referenciales",
                "docentes",
                "bloques",
                "gestor_responsable",
                "planes"
            ]
        }
    },
    "validationLevel": "strict",
    "validationAction": "error"
});