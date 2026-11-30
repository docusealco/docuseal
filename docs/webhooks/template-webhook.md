# Template Webhook

Get template creation and update notifications using these events:

- **'template.created'** is triggered when the template is created.
- **'template.updated'** is triggered when the template is updated.
- **'template.archived'** is triggered when the template is archived.



```json
{
  "event_type": {
    "type": "string",
    "description": "The event type.",
    "enum": [
      "template.created",
      "template.updated",
      "template.archived"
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
        "description": "Unique identifier of the document template."
      },
      "slug": {
        "type": "string",
        "description": "Unique slug of the document template."
      },
      "name": {
        "type": "string",
        "description": "The name of the template."
      },
      "preferences": {
        "type": "object",
        "description": "Template preferences."
      },
      "schema": {
        "type": "array",
        "description": "List of documents attached to the template.",
        "items": {
          "type": "object",
          "properties": {
            "attachment_uuid": {
              "type": "string",
              "description": "Unique identifier of the attached document."
            },
            "name": {
              "type": "string",
              "description": "Name of the attached document."
            }
          }
        }
      },
      "fields": {
        "type": "array",
        "description": "List of fields to be filled in the template.",
        "items": {
          "type": "object",
          "properties": {
            "uuid": {
              "type": "string",
              "description": "Unique identifier of the field."
            },
            "submitter_uuid": {
              "type": "string",
              "description": "Unique identifier of the submitter that filled the field."
            },
            "name": {
              "type": [
                "string",
                "null"
              ],
              "description": "Field name."
            },
            "type": {
              "type": "string",
              "enum": [
                "heading",
                "text",
                "signature",
                "initials",
                "date",
                "number",
                "image",
                "checkbox",
                "multiple",
                "file",
                "radio",
                "select",
                "cells",
                "stamp",
                "payment",
                "phone",
                "verification",
                "kba",
                "strikethrough"
              ],
              "description": "Type of the field (e.g., text, signature, date, initials)."
            },
            "preferences": {
              "type": "object",
              "description": "Field display preferences.",
              "properties": {
                "font_size": {
                  "type": [
                    "integer",
                    "null"
                  ],
                  "description": "Font size of the field value in pixels."
                },
                "font_type": {
                  "type": [
                    "string",
                    "null"
                  ],
                  "description": "Font type of the field value."
                },
                "font": {
                  "type": [
                    "string",
                    "null"
                  ],
                  "description": "Font family of the field value."
                },
                "color": {
                  "type": [
                    "string",
                    "null"
                  ],
                  "description": "Font color of the field value."
                },
                "background": {
                  "type": [
                    "string",
                    "null"
                  ],
                  "description": "Field box background color."
                },
                "align": {
                  "type": [
                    "string",
                    "null"
                  ],
                  "description": "Horizontal alignment of the field text value."
                },
                "valign": {
                  "type": [
                    "string",
                    "null"
                  ],
                  "description": "Vertical alignment of the field text value."
                },
                "format": {
                  "type": [
                    "string",
                    "null"
                  ],
                  "description": "The data format for different field types."
                },
                "price": {
                  "type": [
                    "number",
                    "null"
                  ],
                  "description": "Price value of the payment field. Only for payment fields."
                },
                "currency": {
                  "type": [
                    "string",
                    "null"
                  ],
                  "description": "Currency value of the payment field. Only for payment fields."
                },
                "mask": {
                  "type": [
                    "boolean",
                    "null"
                  ],
                  "description": "Indicates if the field is masked on the document."
                },
                "reasons": {
                  "type": [
                    "array",
                    "null"
                  ],
                  "description": "An array of signature reasons to choose from.",
                  "items": {
                    "type": "string"
                  }
                }
              }
            },
            "areas": {
              "type": "array",
              "description": "List of areas where the field is located in the document.",
              "items": {
                "type": "object",
                "properties": {
                  "x": {
                    "type": "number",
                    "description": "X coordinate of the area where the field is located in the document."
                  },
                  "y": {
                    "type": "number",
                    "description": "Y coordinate of the area where the field is located in the document."
                  },
                  "w": {
                    "type": "number",
                    "description": "Width of the area where the field is located in the document."
                  },
                  "h": {
                    "type": "number",
                    "description": "Height of the area where the field is located in the document."
                  },
                  "attachment_uuid": {
                    "type": "string",
                    "description": "Unique identifier of the attached document where the field is located."
                  },
                  "page": {
                    "type": "integer",
                    "description": "Page number of the attached document where the field is located."
                  }
                }
              }
            }
          }
        }
      },
      "variables_schema": {
        "type": "object",
        "description": "Schema of the dynamic document content variables used in the template."
      },
      "submitters": {
        "type": "array",
        "description": "The list of submitters for the template.",
        "items": {
          "type": "object",
          "properties": {
            "name": {
              "type": "string",
              "description": "The name of the submitter."
            },
            "uuid": {
              "type": "string",
              "description": "Unique identifier of the submitter."
            }
          }
        }
      },
      "author_id": {
        "type": "integer",
        "description": "Unique identifier of the author of the template."
      },
      "archived_at": {
        "type": [
          "string",
          "null"
        ],
        "description": "Date and time when the template was archived."
      },
      "created_at": {
        "type": "string",
        "description": "The date and time when the template was created."
      },
      "updated_at": {
        "type": "string",
        "description": "The date and time when the template was last updated."
      },
      "source": {
        "type": "string",
        "enum": [
          "native",
          "api",
          "embed",
          "mcp"
        ],
        "description": "Source of the template."
      },
      "external_id": {
        "type": [
          "string",
          "null"
        ],
        "description": "Your application-specific unique string key to identify this template within your app."
      },
      "folder_id": {
        "type": "integer",
        "description": "Unique identifier of the folder where the template is located."
      },
      "folder_name": {
        "type": "string",
        "description": "Folder name where the template is located."
      },
      "shared_link": {
        "type": "boolean",
        "description": "Indicates if the template is accessible by link."
      },
      "author": {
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
      "documents": {
        "type": "array",
        "description": "List of documents attached to the template.",
        "items": {
          "type": "object",
          "properties": {
            "id": {
              "type": "integer",
              "description": "Unique identifier of the document."
            },
            "uuid": {
              "type": "string",
              "description": "Unique identifier of the document."
            },
            "url": {
              "type": "string",
              "description": "URL of the document."
            },
            "preview_image_url": {
              "type": "string",
              "description": "Document preview image URL."
            },
            "filename": {
              "type": "string",
              "description": "Document filename."
            }
          }
        }
      }
    }
  }
}
```