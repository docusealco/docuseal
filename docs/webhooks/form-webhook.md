# Form Webhook

During the form filling and signing process, 4 types of events may occur and are dispatched at different stages:

- **'form.viewed'** event is triggered each time the submitter opens the form.
- **'form.started'** event is triggered when the submitter initiates filling out the form.
- **'form.completed'** event is triggered upon successful form completion and signing by one of the parties.
- **'form.declined'** event is triggered when a signer declines the submission.

 It's important to note that each of these events contain information available at the time of dispatch, so some data may be missing or incomplete depending on the specific event. Failed webhook requests (4xx, 5xx) are automatically retried multiple times within 48 hours (every 2^attempt minutes) for all production accounts.  
**Related Guides**  
[Download Signed Documents](https://www.docuseal.com/guides/download-signed-documents)

```json
{
  "event_type": {
    "type": "string",
    "description": "The event type.",
    "enum": [
      "form.viewed",
      "form.started",
      "form.completed",
      "form.declined"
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
    "description": "Submitted form data object.",
    "properties": {
      "id": {
        "type": "integer",
        "description": "The submitter's unique identifier."
      },
      "submission_id": {
        "type": "integer",
        "description": "The unique submission identifier."
      },
      "email": {
        "type": [
          "string",
          "null"
        ],
        "description": "The submitter's email address.",
        "format": "email",
        "examples": [
          "john.doe@example.com"
        ]
      },
      "phone": {
        "type": [
          "string",
          "null"
        ],
        "description": "The submitter's phone number, formatted according to the E.164 standard.",
        "examples": [
          "+1234567890"
        ]
      },
      "name": {
        "type": [
          "string",
          "null"
        ],
        "description": "The submitter's name."
      },
      "ua": {
        "type": [
          "string",
          "null"
        ],
        "description": "The user agent string that provides information about the submitter's web browser."
      },
      "ip": {
        "type": [
          "string",
          "null"
        ],
        "description": "The submitter's IP address."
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
      "decline_reason": {
        "type": [
          "string",
          "null"
        ],
        "description": "The reason provided by the submitter for declining the signing form."
      },
      "created_at": {
        "type": "string",
        "description": "The date and time when the submitter was created."
      },
      "updated_at": {
        "type": "string",
        "description": "The date and time when the submitter was last updated."
      },
      "external_id": {
        "type": [
          "string",
          "null"
        ],
        "description": "Your application-specific unique string key to identify the submitter."
      },
      "status": {
        "type": "string",
        "enum": [
          "completed",
          "declined",
          "opened",
          "sent",
          "awaiting"
        ]
      },
      "role": {
        "type": "string",
        "description": "The role name of the submitter."
      },
      "metadata": {
        "type": "object",
        "description": "Metadata object with additional submitter information."
      },
      "preferences": {
        "type": "object",
        "description": "Submitter preferences."
      },
      "values": {
        "type": "array",
        "description": "An array of the filled values submitted by the submitter.",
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
        "description": "An array of the completed documents.",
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
      "audit_log_url": {
        "type": [
          "string",
          "null"
        ],
        "description": "Audit log file URL."
      },
      "submission_url": {
        "type": "string",
        "description": "The submission URL."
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
      "submission": {
        "type": "object",
        "description": "Submission details of the form.",
        "properties": {
          "id": {
            "type": "integer",
            "description": "The submission unique identifier."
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
          "status": {
            "type": "string",
            "enum": [
              "completed",
              "declined",
              "expired",
              "pending"
            ]
          },
          "url": {
            "type": "string",
            "description": "The submission URL."
          },
          "variables": {
            "type": "object",
            "description": "Dynamic document content variables of the submission."
          },
          "created_at": {
            "type": "string",
            "description": "The date and time when the submission was created."
          }
        }
      }
    }
  }
}
```