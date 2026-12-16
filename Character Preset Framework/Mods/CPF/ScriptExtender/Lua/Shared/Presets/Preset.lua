-- TODO: missing info:
-- Voice? CCCharacterDefinition
-- TODO: apply to dummy during character creation

---@alias CCAData CharacterCreationAppearance

---@class CCStats
---@field BodyShape integer
---@field BodyType integer
---@field Race string
---@field SubRace string

---@class PresetData
---@field CCStats CCStats
---@field CCAppearance CCAData

---@class Preset
---@field _id string
---@field SchemaVersion string
---@field Name string
---@field Author string
---@field Version string
---@field Data PresetData
---@field Dependencies ModDependency[]

Preset = {}

Preset.ErrorCodes = {
    EMPTY_JSON = "EMPTY_JSON",
    INVALID_TABLE = "INVALID_TABLE",
    PARSE_ERROR = "PARSE_ERROR",
    VALIDATION_ERROR = "VALIDATION_ERROR",
}

Preset.ErrorMessages = {
    [Preset.ErrorCodes.EMPTY_JSON] = "Empty JSON string",
    [Preset.ErrorCodes.INVALID_TABLE] = "Preset must be a table",
    [Preset.ErrorCodes.PARSE_ERROR] = "Parse error",
    [Preset.ErrorCodes.VALIDATION_ERROR] = "Validation failed",
}

---@param code string|nil
---@return string message
function Preset.GetErrorMessage(code)
    return Preset.ErrorMessages[code] or JsonLayer.ErrorMessages[code] or tostring(code)
end

--- Generates a unique ID for a preset
---@return string
local function generatePresetId()
    return Ext.Utils.GenerateGuid()
end

--- Extracts unified preset data (Stats + Appearance) from an entity
---@param entity EntityHandle
---@param warnOnMissingStats boolean? Pass true when extracting for preset creation/saving
---@return PresetData|nil
function Preset.ExtractData(entity, warnOnMissingStats)
    return CCA.ExtractData(entity, warnOnMissingStats)
end

--- Creates a new preset from unified character data
---@param name string
---@param author string
---@param version string
---@param unifiedData PresetData
---@return Preset
function Preset.Create(name, author, version, unifiedData)
    ---@type Preset
    local preset = {
        _id = generatePresetId(),
        Name = name,
        Author = author,
        Version = version,
        SchemaVersion = Constants.PRESET_SCHEMA,
        Data = {
            CCStats = {
                BodyShape = 0,
                BodyType = 0,
                Race = "",
                SubRace = ""
            },
            CCAppearance = {
                AccessorySet = "",
                Icon = "",
                field_98 = "",
                AdditionalChoices = {},
                Elements = {},
                EyeColor = "",
                HairColor = "",
                SecondEyeColor = "",
                SkinColor = "",
                Visuals = {}
            }
        },
        Dependencies = {}
    }

    -- Populate Data from UnifiedData
    if unifiedData then
        -- Stats
        if unifiedData.CCStats then
            preset.Data.CCStats = Table.deepcopy(unifiedData.CCStats)
        end

        -- Appearance
        local ccaData = unifiedData.CCAppearance
        if ccaData then
            if ccaData.AdditionalChoices then
                preset.Data.CCAppearance.AdditionalChoices = Table.deepcopy(ccaData.AdditionalChoices)
            end
            if ccaData.Elements then
                preset.Data.CCAppearance.Elements = Table.deepcopy(ccaData.Elements)
            end
            if ccaData.EyeColor then
                preset.Data.CCAppearance.EyeColor = ccaData.EyeColor
            end
            if ccaData.HairColor then
                preset.Data.CCAppearance.HairColor = ccaData.HairColor
            end
            if ccaData.SecondEyeColor then
                preset.Data.CCAppearance.SecondEyeColor = ccaData.SecondEyeColor
            end
            if ccaData.SkinColor then
                preset.Data.CCAppearance.SkinColor = ccaData.SkinColor
            end
            if ccaData.Visuals then
                preset.Data.CCAppearance.Visuals = Table.deepcopy(ccaData.Visuals)
            end

            -- Calculate dependencies based on appearance data
            preset.Dependencies = DependencyScanner:GetDependencies(ccaData)
        end
    end

    return preset
end

--- Serializes a preset to JSON string
---@param preset Preset
---@param beautify? boolean -- Default: true
---@return string? jsonString -- Returns nil on error
---@return string? errorMessage
function Preset.Serialize(preset, beautify)
    if beautify == nil then
        beautify = true
    end

    -- Validate preset structure before serialization
    local valid, err = Preset.Validate(preset)
    if not valid then
        return nil, "Validation failed: " .. err
    end

    local success, result = pcall(function()
        return Ext.Json.Stringify(preset, {
            Beautify = beautify,
            StringifyInternalTypes = false,
            IterateUserdata = false,
            AvoidRecursion = true,
            MaxDepth = 64,
            LimitDepth = 64,
            LimitArrayElements = 1000
        })
    end)

    if success then
        return result, nil
    else
        return nil, "Serialization error: " .. tostring(result)
    end
end

--- Normalizes and validates a parsed preset table.
---@param preset table
---@return Preset|nil preset
---@return string? errorCode
function Preset.FromTable(preset)
    if type(preset) ~= "table" then
        return nil, Preset.ErrorCodes.INVALID_TABLE
    end

    PresetCompat.NormalizePresetMetallicTint(preset)

    local valid, err = Preset.Validate(preset)
    if not valid then
        return nil, Preset.ErrorCodes.VALIDATION_ERROR
    end

    ---@cast preset Preset
    return preset, nil
end

--- Deserializes a JSON string to a preset object
---@param jsonString string
---@return Preset|nil preset -- Returns nil on error
---@return string? errorCode
function Preset.Deserialize(jsonString)
    if not jsonString or jsonString == "" then
        return nil, Preset.ErrorCodes.EMPTY_JSON
    end

    local success, result = pcall(function()
        return Ext.Json.Parse(jsonString)
    end)

    if not success then
        return nil, Preset.ErrorCodes.PARSE_ERROR
    end

    return Preset.FromTable(result)
end

--- Validates a preset object structure
---@param preset Preset|table
---@return boolean isValid
---@return string? errorMessage
function Preset.Validate(preset)
    return PresetValidator.Validate(preset)
end

--- Converts a preset's Data to a CCA-compatible table
---@param preset Preset
---@return CharacterCreationAppearance|nil ccaTable
function Preset.ToCCATable(preset)
    CPFPrint(2, "Converting preset to CCA table")
    ---@type CCAData
    if not preset or not preset.Data or not preset.Data.CCAppearance then
        CPFWarn(0, "Invalid preset data")
        return nil
    end

    local sourceData = preset.Data.CCAppearance

    local ccaTable = {
        AccessorySet = "",
        Icon = "",
        field_98 = "",
        AdditionalChoices = sourceData.AdditionalChoices or {},
        Elements = sourceData.Elements or {},
        EyeColor = sourceData.EyeColor or "",
        HairColor = sourceData.HairColor or "",
        SecondEyeColor = sourceData.SecondEyeColor or "",
        SkinColor = sourceData.SkinColor or "",
        Visuals = sourceData.Visuals or {}
    }

    return ccaTable
end

local function appendStatsWarnings(warnings, statsData)
    if not statsData then return end
    if not statsData.Race or statsData.Race == "" then
        table.insert(warnings, "Missing or empty Race")
    end
    if not statsData.BodyType then
        table.insert(warnings, "Missing BodyType")
    end
    if not statsData.BodyShape then
        table.insert(warnings, "Missing BodyShape")
    end
end

local function appendAppearanceWarnings(warnings, appearanceData)
    if not appearanceData.EyeColor or appearanceData.EyeColor == "" then
        table.insert(warnings, "Missing or empty EyeColor")
    end
    if not appearanceData.HairColor or appearanceData.HairColor == "" then
        table.insert(warnings, "Missing or empty HairColor")
    end
    if not appearanceData.SkinColor or appearanceData.SkinColor == "" then
        table.insert(warnings, "Missing or empty SkinColor")
    end
    if not appearanceData.Elements or #appearanceData.Elements == 0 then
        table.insert(warnings, "Missing or empty Elements array")
    end
end

local function appendVisualWarnings(warnings, appearanceData, preset)
    if not appearanceData.Visuals or #appearanceData.Visuals == 0 then
        table.insert(warnings, "Missing or empty Visuals array")
        return
    end
    local warning = PresetValidator.GetVisualWarning(preset)
    if warning then table.insert(warnings, warning) end
end

--- Validates and logs any missing or problematic fields in a preset
---@param preset Preset
---@return table warnings -- Array of warning messages
function Preset.GetWarnings(preset)
    local warnings = {}

    if not preset or not preset.Data or not preset.Data.CCAppearance or not preset.Data.CCStats then
        table.insert(warnings, "Missing Data field or CCAppearance or CCStats")
        return warnings
    end

    ---@type CCAData
    local appearanceData = preset.Data.CCAppearance
    appendStatsWarnings(warnings, preset.Data.CCStats)
    appendAppearanceWarnings(warnings, appearanceData)
    appendVisualWarnings(warnings, appearanceData, preset)

    return warnings
end

--- Exports a preset to a file
---@param preset Preset
---@param filePath string
---@return boolean success
---@return string? errorMessage
function Preset.ExportToFile(preset, filePath)
    local jsonString, err = Preset.Serialize(preset, true)
    if not jsonString then
        return false, err
    end

    local success, writeErr = pcall(function()
        Ext.IO.SaveFile(filePath, jsonString)
    end)

    if success then
        return true, nil
    else
        return false, "File write error: " .. tostring(writeErr)
    end
end

--- Saves a user preset with optional portrait generation
---@param preset Preset The preset to save
---@param targetEntity? EntityHandle Optional entity to use for portrait generation
---@return boolean success
---@return string? errorMessage
function Preset.SaveUserPreset(preset, targetEntity)
    -- Validate preset first
    local valid, err = Preset.Validate(preset)
    if not valid then
        return false, "Validation failed: " .. tostring(err)
    end

    -- Use PresetManager to save and register (handles both file and index)
    if not (PresetManager and PresetManager.SaveUserPreset) then
        return false, "PresetManager not available"
    end

    local success, regErr = PresetManager.SaveUserPreset(preset)
    if not success then
        return false, "Failed to register preset: " .. tostring(regErr)
    end

    -- -- Generate preset portrait if enabled and entity provided
    -- if targetEntity and PresetFileManager and PresetFileManager.SavePresetPortrait then
    --     local portraitSuccess, portraitErr = PresetFileManager:SavePresetPortrait(preset, targetEntity)
    --     if not portraitSuccess then
    --         CPFWarn(1, "Failed to save preset portrait: " .. tostring(portraitErr))
    --         -- Don't fail the entire operation, just log the warning
    --     end
    -- end

    return true, nil
end

--- Imports a preset from a file
---@param filePath string
---@param mode? string
---@return Preset|nil preset
---@return string? errorCode
function Preset.ImportFromFile(filePath, mode)
    local data, err = JsonLayer:Load(filePath, mode)
    if not data then
        return nil, err
    end

    return Preset.FromTable(data)
end

---@class ModDepInfo
---@field Name string
---@field UUID string
---@field IsLoaded boolean
---@field Resources ModResource[]

---@class ModResource
---@field DisplayName string
---@field ResourceUUID string
---@field SlotName string

--- Gets all mods used by a preset with their availability status
---@param preset Preset
---@return ModDepInfo[] mods
function Preset.GetMods(preset)
    local mods = {}

    if not preset or not preset.Dependencies then
        return mods
    end

    for _, depEntry in ipairs(preset.Dependencies) do
        for modUUID, modInfo in pairs(depEntry) do
            table.insert(mods, {
                Name = modInfo.ModName or "Unknown Mod",
                UUID = modUUID,
                IsLoaded = Ext.Mod.IsModLoaded(modUUID),
                Resources = modInfo.Resources
            })
        end
    end

    return mods
end
