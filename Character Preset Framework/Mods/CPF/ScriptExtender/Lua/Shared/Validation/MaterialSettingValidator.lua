---@class MaterialSettingValidator
--- Validates CharacterCreationAppearanceMaterialSetting objects
MaterialSettingValidator = {}

---@class MaterialNumberFieldSpec
---@field name string
---@field type string

---@param value any
---@return table<any, any>|nil
local function stringifyAndParse(value)
    local stringified = Ext.Json.Stringify(value)
    if not stringified then return nil end
    ---@type table<any, any>|nil
    return Ext.Json.Parse(stringified)
end

---@param value any
---@return table<any, any>|nil
local function convertToTable(value)
    ---@type boolean
    local success
    ---@type table<any, any>|nil
    local converted
    -- Ext.Json.Stringify and Parse raise when the userdata cannot be serialized.
    success, converted = pcall(stringifyAndParse, value)
    if not success or type(converted) ~= "table" then return nil end
    return converted
end

---@param setting table<any, any>
---@param fieldPath string
---@return boolean isValid
---@return string? errorMessage
local function validateUuidFields(setting, fieldPath)
    local uuidFields = { "Color", "Material" }
    for _, field in ipairs(uuidFields) do
        local value = setting[field]
        if value ~= nil then
            local isValid, err = UuidValidator.ValidateUuidField(value, fieldPath .. "." .. field)
            if not isValid then return false, err end
        end
    end
    return true
end

---@param setting table<any, any>
---@param fieldPath string
---@return boolean isValid
---@return string? errorMessage
local function validateNumberFields(setting, fieldPath)
    ---@type MaterialNumberFieldSpec[]
    local numberFields = {
        { name = "ColorIntensity", type = "number" },
        { name = "GlossyTint", type = "number" },
        { name = "MetallicTint", type = "number" },
    }

    for _, field in ipairs(numberFields) do
        local value = setting[field.name]
        if value ~= nil and type(value) ~= field.type then
            return false, string.format("%s.%s must be a %s, got %s", fieldPath, field.name, field.type, type(value))
        end
    end
    return true
end

--- Validates a CharacterCreationAppearanceMaterialSetting object
---@param materialSetting any
---@param fieldPath? string
---@return boolean isValid
---@return string? errorMessage
function MaterialSettingValidator.Validate(materialSetting, fieldPath)
    fieldPath = fieldPath or "MaterialSetting"

    if materialSetting == nil then return true end

    if type(materialSetting) ~= "table" and type(materialSetting) ~= "userdata" then
        return false, string.format("%s must be a table or userdata, got %s", fieldPath, type(materialSetting))
    end

    -- If it's userdata, try to convert to table for validation
    ---@type table<any, any>
    local setting = materialSetting
    if type(setting) == "userdata" then
        local converted = convertToTable(setting)
        if not converted then return false, string.format("%s could not be converted to a valid table", fieldPath) end
        setting = converted
    end

    local isValid, err = validateUuidFields(setting, fieldPath)
    if not isValid then return false, err end

    return validateNumberFields(setting, fieldPath)
end

--- Validates an array of CharacterCreationAppearanceMaterialSetting objects
---@param elements any
---@param fieldPath string
---@return boolean isValid
---@return string? errorMessage
function MaterialSettingValidator.ValidateArray(elements, fieldPath)
    if elements == nil then return true end

    if type(elements) ~= "table" and type(elements) ~= "userdata" then
        return false, string.format("%s must be a table or userdata, got %s", fieldPath, type(elements))
    end

    -- If it's userdata, try to convert to table for validation
    ---@type table<integer, any>
    local elementsTable = elements
    if type(elements) == "userdata" then
        local converted = convertToTable(elements)
        if not converted then return false, string.format("Could not convert %s to a valid table", fieldPath) end
        ---@cast converted table<integer, any>
        elementsTable = converted
    end

    if not UuidValidator.IsDenseArray(elementsTable) then
        return false, string.format("%s must be a dense array", fieldPath)
    end

    for i, element in ipairs(elementsTable) do
        local isValid, err = MaterialSettingValidator.Validate(element, string.format("%s[%d]", fieldPath, i))
        if not isValid then return false, err end
    end

    return true
end

return MaterialSettingValidator
