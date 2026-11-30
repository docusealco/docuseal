# Submission Webhook

Get submission creation, completion, expiration, and archiving notifications using these events:

- **'submission.created'** event is triggered when the submission is created.
- **'submission.completed'** event is triggered when the submission is completed by all signing parties.
- **'submission.expired'** event is triggered when the submission expires.
- **'submission.archived'** event is triggered when the submission is archived.



```json
{
  "event_type": {
    "type": "string",
    "description": "The event type.",
    "enum": [
      "submission.created",
      "submission.completed",
      "submission.expired",
      "submission.archived"
    ]
  },
  "timestamp": {
    "type": "string",
    "description": "The event timestamp.",
    "examples": [
      "2023-09-24T11:20:42Z"
    ],
    "format": "date-time"
  },
  "data": {
    "type": "object",
    "properties": {
      "id": {
        "type": "integer",
        "description": "Submission unique ID number."
      },
      "name": {
        "type": [
          "string",
          "null"
        ],
        "description": "Name of the document submission.",
        "examples": [
          "Test Submission Document"
        ]
      },
      "slug": {
        "type": "string",
        "description": "Unique slug of the submission."
      },
      "source": {
        "type": "string",
        "enum": [
          "invite",
          "bulk",
          "api",
          "embed",
          "mcp",
          "link",
          "self"
        ],
        "description": "The source of the submission."
      },
      "submitters_order": {
        "type": "string",
        "enum": [
          "random",
          "preserved"
        ],
        "description": "The order of submitters."
      },
      "audit_log_url": {
        "type": [
          "string",
          "null"
        ],
        "description": "Audit log file URL."
      },
      "combined_document_url": {
        "type": [
          "string",
          "null"
        ],
        "description": "Combined PDF file URL with documents and Audit Log."
      },
      "created_at": {
        "type": "string",
        "description": "The date and time when the submission was created."
      },
      "updated_at": {
        "type": "string",
        "description": "The date and time when the submission was last updated."
      },
      "archived_at": {
        "type": [
          "string",
          "null"
        ],
        "description": "The date and time when the submission was archived."
      },
      "expire_at": {
        "type": [
          "string",
          "null"
        ],
        "description": "The date and time when the submission will expire and no longer be available for signing."
      },
      "variables": {
        "type": "object",
        "description": "Dynamic content variables object used in dynamic template documents."
      },
      "submitters": {
        "type": "array",
        "description": "The list of submitters.",
        "items": {
          "type": "object",
          "properties": {
            "id": {
              "type": "integer",
              "description": "Submitter unique ID number."
            },
            "submission_id": {
              "type": "integer",
              "description": "Submission unique ID number."
            },
            "uuid": {
              "type": "string",
              "description": "Submitter UUID."
            },
            "email": {
              "type": [
                "string",
                "null"
              ],
              "description": "The email address of the submitter."
            },
            "slug": {
              "type": "string",
              "description": "Unique key to be used in the form signing link and embedded form."
            },
            "sent_at": {
              "type": [
                "string",
                "null"
              ],
              "description": "The date and time when the signing request was sent to the submitter."
            },
            "opened_at": {
              "type": [
                "string",
                "null"
              ],
              "description": "The date and time when the submitter opened the signing form."
            },
            "completed_at": {
              "type": [
                "string",
                "null"
              ],
              "description": "The date and time when the submitter completed the signing form."
            },
            "declined_at": {
              "type": [
                "string",
                "null"
              ],
              "description": "The date and time when the submitter declined the signing form."
            },
            "created_at": {
              "type": "string",
              "description": "The date and time when the submitter was created."
            },
            "updated_at": {
              "type": "string",
              "description": "The date and time when the submitter was last updated."
            },
            "name": {
              "type": [
                "string",
                "null"
              ],
              "description": "The name of the submitter."
            },
            "phone": {
              "type": [
                "string",
                "null"
              ],
              "description": "The phone number of the submitter."
            },
            "external_id": {
              "type": [
                "string",
                "null"
              ],
              "description": "Your application-specific unique string key to identify this submitter within your app."
            },
            "status": {
              "type": "string",
              "enum": [
                "completed",
                "declined",
                "opened",
                "sent",
                "awaiting"
              ],
              "description": "The status of signing request for the submitter."
            },
            "values": {
              "type": "array",
              "description": "An array of pre-filled values for the submitter.",
              "items": {
                "type": "object",
                "properties": {
                  "field": {
                    "type": "string",
                    "description": "Document template field name."
                  },
                  "value": {
                    "oneOf": [
                      {
                        "type": "string"
                      },
                      {
                        "type": "integer"
                      },
                      {
                        "type": "number"
                      },
                      {
                        "type": "boolean"
                      },
                      {
                        "type": "array",
                        "items": {
                          "oneOf": [
                            {
                              "type": "string"
                            },
                            {
                              "type": "integer"
                            },
                            {
                              "type": "number"
                            },
                            {
                              "type": "boolean"
                            }
                          ]
                        }
                      },
                      {
                        "type": "null"
                      }
                    ],
                    "description": "Pre-filled value of the field."
                  }
                }
              }
            },
            "documents": {
              "type": "array",
              "description": "An array of completed or signed documents by the submitter.",
              "items": {
                "type": "object",
                "properties": {
                  "name": {
                    "type": "string",
                    "description": "Document name."
                  },
                  "url": {
                    "type": "string",
                    "description": "Document URL."
                  }
                }
              }
            },
            "role": {
              "type": "string",
              "description": "The role of the submitter in the signing process."
            },
            "metadata": {
              "type": "object",
              "description": "Metadata object with additional submitter information."
            },
            "preferences": {
              "type": "object",
              "description": "Submitter preferences."
            }
          }
        }
      },
      "template": {
        "type": "object",
        "properties": {
          "id": {
            "type": "integer",
            "description": "Unique identifier of the document template."
          },
          "name": {
            "type": "string",
            "description": "The name of the template."
          },
          "external_id": {
            "type": [
              "string",
              "null"
            ],
            "description": "Your application-specific unique string key to identify this template within your app."
          },
          "folder_name": {
            "type": "string",
            "description": "Folder name where the template is located."
          },
          "created_at": {
            "type": "string",
            "description": "The date and time when the template was created."
          },
          "updated_at": {
            "type": "string",
            "description": "The date and time when the template was last updated."
          }
        }
      },
      "created_by_user": {
        "oneOf": [
          {
            "type": "object",
            "properties": {
              "id": {
                "type": "integer",
                "description": "Unique identifier of the user."
              },
              "first_name": {
                "type": [
                  "string",
                  "null"
                ],
                "description": "The first name of the user."
              },
              "last_name": {
                "type": [
                  "string",
                  "null"
                ],
                "description": "The last name of the user."
              },
              "email": {
                "type": "string",
                "description": "The email address of the user."
              }
            }
          },
          {
            "type": "null"
          }
        ]
      },
      "submission_events": {
        "type": "array",
        "description": "An array of events related to the submission.",
        "items": {
          "type": "object",
          "properties": {
            "id": {
              "type": "integer",
              "description": "Submission event unique ID number."
            },
            "submitter_id": {
              "type": "integer",
              "description": "Unique identifier of the submitter that triggered the event."
            },
            "event_type": {
              "type": "string",
              "enum": [
                "send_email",
                "bounce_email",
                "complaint_email",
                "send_reminder_email",
                "send_sms",
                "send_2fa_sms",
                "open_email",
                "click_email",
                "click_sms",
                "phone_verified",
                "start_form",
                "start_verification",
                "complete_verification",
                "view_form",
                "invite_party",
                "complete_form",
                "decline_form",
                "api_complete_form"
              ],
              "description": "Event type."
            },
            "event_timestamp": {
              "type": "string",
              "description": "Date and time when the event was triggered."
            },
            "data": {
              "type": "object",
              "description": "Additional event details object."
            }
          }
        }
      },
      "documents": {
        "type": "array",
        "description": "An array of completed or signed documents of the submission.",
        "items": {
          "type": "object",
          "properties": {
            "name": {
              "type": "string",
              "description": "Document name."
            },
            "url": {
              "type": "string",
              "description": "Document URL."
            }
          }
        }
      },
      "status": {
        "type": "string",
        "enum": [
          "completed",
          "declined",
          "expired",
          "pending"
        ],
        "description": "The status of the submission."
      },
      "completed_at": {
        "type": [
          "string",
          "null"
        ],
        "description": "The date and time when the submission was completed."
      }
    }
  }
}
```