---@alias FieldValidator fun(value: any, fieldPath: string): boolean, string?

---@class ValidatorRegistry
---@field _validators table<string, FieldValidator>
--- Manages registration and retrieval of field validators
ValidatorRegistry = {}
ValidatorRegistry._validators = {}

--- Registers a new validator for a specific field
---@param fieldName string The name of the field to validate
---@param validator FieldValidator The validation function (value, fieldPath) -> (boolean, string?)
function ValidatorRegistry.Register(fieldName, validator)
    ValidatorRegistry._validators[fieldName] = validator
end

--- Gets a validator for a specific field
---@param fieldName string The name of the field
---@return FieldValidator? validator The validator function or nil if not found
function ValidatorRegistry.GetValidator(fieldName)
    return ValidatorRegistry._validators[fieldName]
end

--- Gets all registered validators
---@return table<string, FieldValidator> validators Map of field names to validator functions
function ValidatorRegistry.GetAllValidators()
    return ValidatorRegistry._validators
end

return ValidatorRegistry
