# BotGames Schemas

This directory contains the contract definitions for the BotGames system.

## Structure

```
schemas/
├── v1/                    # Schema version 1
│   ├── models/           # JSON Schema definitions
│   │   ├── permit.json   # Permit model schema
│   │   ├── session.json  # Session model schema
│   │   ├── runbook.json  # Runbook model schema
│   │   └── persona.json  # Persona model schema
│   └── openapi/          # OpenAPI 3.1 specifications
│       ├── scheduler.yaml     # Scheduler API
│       ├── runbook-api.yaml   # Runbook API
│       └── runner.yaml        # Runner status API
└── README.md             # This file
```

## Schema Versioning

### Version Strategy
- **Major versions** (v1 → v2): Breaking changes, incompatible with previous version
- **Minor versions** (v1.1 → v1.2): Additive changes, backward compatible
- **Patch versions** (v1.1.1 → v1.1.2): Bug fixes, no schema changes

### Backward Compatibility Rules

#### Allowed (Non-breaking) Changes
- Adding new optional fields to objects
- Adding new enum values (with defaults)
- Making required fields optional
- Adding new endpoints to OpenAPI specs
- Adding new response codes
- Expanding field descriptions

#### Forbidden (Breaking) Changes
- Removing fields or endpoints
- Changing field types
- Making optional fields required
- Removing enum values
- Changing response schemas
- Renaming fields

### Schema Evolution Process

1. **Propose Changes**: Document the change and impact analysis
2. **Update Schema**: Modify JSON Schema and OpenAPI files
3. **Validate**: Run `make validate` to check schema consistency
4. **Generate SDK**: Run `make sdk` to generate updated models
5. **Test**: Verify all services work with new schemas
6. **Version**: Update version numbers if needed

## Development Workflow

### Adding New Models

1. Create JSON Schema in `v1/models/new-model.json`:
```json
{
  "$schema": "https://json-schema.org/draft/2020-12/schema",
  "title": "NewModel",
  "type": "object",
  "properties": {
    "id": {
      "type": "string",
      "description": "Unique identifier"
    }
  },
  "required": ["id"]
}
```

2. Update OpenAPI specs to reference the new model
3. Run `make sdk` to generate Pydantic models
4. Update services to use the new model

### Modifying Existing Models

1. Check if change is backward compatible
2. Update the JSON Schema
3. Update related OpenAPI specs
4. Run validation: `make validate`
5. Regenerate SDK: `make sdk`
6. Test all affected services

### SDK Generation

The SDK is generated from these schemas using:
- **Models**: `datamodel-codegen` converts JSON Schema → Pydantic models
- **Clients**: `openapi-generator` converts OpenAPI specs → HTTP clients

Generated code location: `sdk/src/botgames_sdk/`

## Schema Standards

### JSON Schema Guidelines

- Use JSON Schema Draft 2020-12
- Include `title` and `description` for all schemas
- Use meaningful property names (snake_case)
- Include `examples` where helpful
- Define validation constraints (min/max, patterns)
- Use `$ref` for reusable components

### OpenAPI Guidelines

- Use OpenAPI 3.1.0
- Follow RESTful conventions
- Include comprehensive `summary` and `description`
- Use appropriate HTTP status codes
- Define error response schemas
- Include request/response examples
- Use tags for logical grouping

### Field Naming Conventions

- **snake_case** for JSON properties
- **Timestamps**: Use `_ts` suffix for monotonic time, `_at` for datetime
- **IDs**: Use `_id` suffix for identifiers
- **Counts**: Use `_count` suffix for quantities
- **Flags**: Use `is_` prefix for booleans

### Common Patterns

#### Timestamps
```json
{
  "due_ts": {
    "type": "number",
    "description": "Due time in monotonic seconds"
  },
  "created_at": {
    "type": "string",
    "format": "date-time",
    "description": "Creation timestamp in ISO 8601"
  }
}
```

#### Identifiers
```json
{
  "permit_id": {
    "type": "string",
    "pattern": "^[a-zA-Z0-9_-]+$",
    "description": "Unique permit identifier"
  }
}
```

#### Enums
```json
{
  "status": {
    "type": "string",
    "enum": ["pending", "running", "completed", "error"],
    "description": "Current status"
  }
}
```

## Validation

Run validation with:
```bash
make validate
```

This checks:
- JSON Schema syntax
- OpenAPI specification validity
- Cross-reference consistency
- Generated SDK compilation

## Tools

- **JSON Schema Validator**: Built into validation script
- **OpenAPI Validator**: Uses Python OpenAPI tools
- **SDK Generator**: `datamodel-codegen` + `openapi-generator`
- **Schema Linting**: Integrated with `make lint`

## References

- [JSON Schema Specification](https://json-schema.org/)
- [OpenAPI 3.1 Specification](https://swagger.io/specification/)
- [BotGames Architecture Overview](../docs/solution-design/architecture/overview.md#sdk-architecture)
- [SDK Architecture ADR](../docs/ADR-0002-sdk-architecture.md)