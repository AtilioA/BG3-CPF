---@class PresetCompat
PresetCompat = {}

---@param value any
---@return boolean
function PresetCompat.IsLegacyMetallicTintValue(value)
    if type(value) ~= "number" then return false end

    if value ~= math.floor(value) then return false end

    return value < 0 or value > 1
end

---@param value number
---@return number
local function unpackFloat(value)
    ---@type number
    local unpacked = string.unpack("<f", string.pack("<I4", value))
    return unpacked
end

---@param value number
---@return number|nil
function PresetCompat.UInt32BitsToFloat(value)
    ---@type boolean
    local success
    ---@type number|nil
    local converted
    -- Malformed packed bytes make string.unpack raise an error.
    success, converted = pcall(unpackFloat, value)

    if success and converted ~= nil and converted == converted and converted >= 0 and converted <= 1 then
        return converted
    end

    return nil
end

---@param preset any
---@return integer convertedCount
function PresetCompat.NormalizePresetMetallicTint(preset)
    if type(preset) ~= "table" then return 0 end

    ---@type table<integer, any>|nil
    local elements = preset.Data and preset.Data.CCAppearance and preset.Data.CCAppearance.Elements

    if type(elements) ~= "table" then return 0 end

    local convertedCount = 0

    for _, element in ipairs(elements) do
        if type(element) == "table" or type(element) == "userdata" then
            local metallicTint = element.MetallicTint
            if PresetCompat.IsLegacyMetallicTintValue(metallicTint) then
                local converted = PresetCompat.UInt32BitsToFloat(metallicTint)
                if converted ~= nil then
                    element.MetallicTint = converted
                    convertedCount = convertedCount + 1
                    CPFDebug(2, "Converted legacy MetallicTint %s to %.6f", metallicTint, converted)
                end
            end
        end
    end

    return convertedCount
end

return PresetCompat
