---@class AdditionalChoicesValidator
--- Validates AdditionalChoices arrays in CharacterCreationAppearance
AdditionalChoicesValidator = {}

--- @param value any
--- @return table<integer, any>|nil
local function stringifyAndParse(value)
    local stringified = Ext.Json.Stringify(value)
    if not stringified then return nil end
    ---@type table<integer, any>|nil
    return Ext.Json.Parse(stringified)
end

--- Converts userdata to a plain table by JSON round-trip.
---@param value any
---@return table<integer, any>|nil
local function convertToTable(value)
    ---@type boolean
    local success
    ---@type table<integer, any>|nil
    local converted
    -- Ext.Json.Stringify and Parse raise when the userdata cannot be serialized.
    success, converted = pcall(stringifyAndParse, value)
    if not success or type(converted) ~= "table" then return nil end
    return converted
end

--- Validates an AdditionalChoices array
---@param choices any
---@param fieldPath string Path to the field for error messages
---@return boolean isValid
---@return string? errorMessage
function AdditionalChoicesValidator.Validate(choices, fieldPath)
    if not choices then return true end

    if type(choices) ~= "table" and type(choices) ~= "userdata" then
        return false, string.format("%s must be a table, got %s", fieldPath, type(choices))
    end

    -- If it's userdata, try to convert to table for validation
    ---@type table<integer, any>
    local choicesTable = choices
    if type(choices) == "userdata" then
        local converted = convertToTable(choices)
        if not converted then return false, string.format("Could not convert %s to a valid table", fieldPath) end
        choicesTable = converted
    end

    for i, choice in ipairs(choicesTable) do
        if type(choice) ~= "number" then
            return false, string.format("%s[%d] must be a number, got %s", fieldPath, i, type(choice))
        end
    end

    return true
end

return AdditionalChoicesValidator
