---@class PresetValidator
--- Coordinates validation of preset objects by delegating to registered validators
PresetValidator = {}

---@class PresetRequiredField
---@field name string
---@field type string
---@field allowEmpty boolean

---@class PresetUuidFieldSpec
---@field name string
---@field required boolean

--- Well-formedness of the preset's top-level fields.
---@param preset any
---@param requiredFields PresetRequiredField[]
---@return boolean isValid
---@return string? errorMessage
function PresetValidator.ValidateTopLevel(preset, requiredFields)
    for _, field in ipairs(requiredFields) do
        ---@type any
        local value = preset[field.name]
        local valueType = type(value)

        if value == nil then return false, string.format("Missing required field: '%s'", field.name) end

        -- Handle userdata that should be treated as tables
        if valueType == "userdata" and field.type == "table" then
            -- Ext.Json.Stringify can raise when the value contains cycles or unsupported data.
            local success = pcall(function()
                return Ext.Json.Stringify(value) and true
            end)
            if not success then
                return false, string.format("Field '%s' could not be converted to a table", field.name)
            end
        elseif valueType ~= field.type then
            return false, string.format("Field '%s' must be of type '%s', got '%s'", field.name, field.type, valueType)
        end

        if not field.allowEmpty and value == "" then
            return false, string.format("Field '%s' cannot be empty", field.name)
        end
    end

    return true
end

---@param appearanceData any
---@return boolean isValid
---@return string? errorMessage
local function validateAppearanceUuidFields(appearanceData)
    ---@type PresetUuidFieldSpec[]
    local uuidFields = {
        { name = "EyeColor", required = false },
        { name = "HairColor", required = false },
        { name = "SecondEyeColor", required = false },
        { name = "SkinColor", required = false },
        { name = "AccessorySet", required = false },
        { name = "Icon", required = false },
        { name = "field_98", required = false },
    }

    ---@type table<string, any>
    local fields = appearanceData

    for _, field in ipairs(uuidFields) do
        local value = fields[field.name]
        if value ~= nil then
            local isValid, err = UuidValidator.ValidateUuidField(value, "Data." .. field.name, true)
            if not isValid then return false, err end
        elseif field.required then
            return false, string.format("Missing required field: 'Data.%s'", field.name)
        end
    end

    return true
end

---@param stats table<string, any>
---@return boolean isValid
---@return string? errorMessage
local function validateStats(stats)
    for field, expected in pairs({ Race = "string", SubRace = "string", BodyType = "number", BodyShape = "number" }) do
        local value = stats[field]
        if value ~= nil and type(value) ~= expected then
            return false, string.format("Data.CCStats.%s must be a %s", field, expected)
        end
    end
    return true
end

---@param appearanceData any
---@return boolean isValid
---@return string? errorMessage
local function validateRegisteredFields(appearanceData)
    ---@type table<string, any>
    local fields = appearanceData

    for fieldName, validator in pairs(ValidatorRegistry.GetAllValidators()) do
        if fields[fieldName] ~= nil then
            local isValid, err = validator(fields[fieldName], "Data." .. fieldName)
            if not isValid then return false, err end
        end
    end

    return true
end

--- Validates a preset object structure
---@param preset Preset|table
---@return boolean isValid
---@return string? errorMessage
function PresetValidator.Validate(preset)
    -- Type checking
    if type(preset) ~= "table" then return false, "Preset must be a table" end

    -- Check required top-level fields
    ---@type PresetRequiredField[]
    local requiredFields = {
        { name = "_id", type = "string", allowEmpty = false },
        { name = "SchemaVersion", type = "string", allowEmpty = false },
        { name = "Name", type = "string", allowEmpty = false },
        { name = "Author", type = "string", allowEmpty = true },
        { name = "Version", type = "string", allowEmpty = false },
        { name = "Data", type = "table", allowEmpty = false },
    }

    -- Validate top-level structure
    local isValid, err = PresetValidator.ValidateTopLevel(preset, requiredFields)
    if not isValid then return false, err end

    -- Delegate to specialized validators for the Data section
    local dataValid, dataErr = PresetValidator.ValidateData(preset.Data)
    if not dataValid then return false, dataErr end

    -- Validate dependencies
    return PresetValidator.ValidateDependencies(preset.Dependencies)
end

--- Validates the Data section of a preset using registered validators
---@param data PresetData
---@return boolean isValid
---@return string? errorMessage
function PresetValidator.ValidateData(data)
    if not data or type(data.CCStats) ~= "table" then return false, "Data.CCStats must be a table" end

    local appearanceData = data.CCAppearance
    if type(appearanceData) ~= "table" and type(appearanceData) ~= "userdata" then
        return false, "Data.CCAppearance must be a table"
    end

    local isValid, err = validateStats(data.CCStats)
    if not isValid then return false, err end

    isValid, err = validateAppearanceUuidFields(appearanceData)
    if not isValid then return false, err end

    return validateRegisteredFields(appearanceData)
end

---@param uuid string
---@return boolean
local function isVisualInstalled(uuid)
    return uuid == Constants.NULL_UUID
        or Ext.StaticData.Get(uuid, "CharacterCreationAppearanceVisual") ~= nil
        or Ext.StaticData.Get(uuid, "CharacterCreationSharedVisual") ~= nil
end

---@param uuid string?
---@return boolean
local function isMaterialInstalled(uuid)
    return not uuid
        or uuid == Constants.NULL_UUID
        or Ext.StaticData.Get(uuid, "CharacterCreationAppearanceMaterial") ~= nil
end

--- Find content missing from the current load order.
--- Check only when warning or applying, never during import or registry validation.
---@param appearance CCAData Must have passed ValidateData
---@return integer[] visuals Positions in Visuals
---@return integer[] materials Positions in Elements
function PresetValidator.GetMissingContent(appearance)
    ---@type integer[], integer[]
    local visuals, materials = {}, {}
    for index, uuid in ipairs(appearance.Visuals or {}) do
        if not isVisualInstalled(uuid) then table.insert(visuals, index) end
    end
    for index, element in ipairs(appearance.Elements or {}) do
        if not isMaterialInstalled(element.Material) then table.insert(materials, index) end
    end
    return visuals, materials
end

---@param uuid string?
---@param bank ExtResourceManagerType
---@return boolean
local function isColorInstalled(uuid, bank)
    return not uuid or uuid == "" or uuid == Constants.NULL_UUID or Ext.StaticData.Get(uuid, bank) ~= nil
end

---@param appearance CCAData Must have passed ValidateData
---@return string[] names
local function getMissingColors(appearance)
    ---@type string[]
    local names = {}
    if not isColorInstalled(appearance.SkinColor, "CharacterCreationSkinColor") then
        table.insert(names, Loca.Get(Loca.Keys.RESOURCE_SKIN_COLOR))
    end
    if not isColorInstalled(appearance.HairColor, "CharacterCreationHairColor") then
        table.insert(names, Loca.Get(Loca.Keys.RESOURCE_HAIR_COLOUR))
    end
    if
        not isColorInstalled(appearance.EyeColor, "CharacterCreationEyeColor")
        or not isColorInstalled(appearance.SecondEyeColor, "CharacterCreationEyeColor")
    then
        table.insert(names, Loca.Get(Loca.Keys.RESOURCE_EYE_COLOUR))
    end
    for index, element in ipairs(appearance.Elements or {}) do
        -- A missing material is listed on its own.
        if isMaterialInstalled(element.Material) and not isColorInstalled(element.Color, "ColorDefinition") then
            table.insert(names, "#" .. index)
        end
    end
    return names
end

---@param appearance CCAData
---@return string[] warnings
function PresetValidator.GetMissingContentWarnings(appearance)
    local visuals, materials = PresetValidator.GetMissingContent(appearance)
    ---@type string[]
    local warnings = {}
    if #visuals > 0 then table.insert(warnings, Loca.Format(Loca.Keys.WARN_MISSING_VISUALS, #visuals)) end
    if #materials > 0 then
        table.insert(warnings, Loca.Format(Loca.Keys.WARN_MISSING_MATERIALS, "#" .. table.concat(materials, ", #")))
    end
    local colors = getMissingColors(appearance)
    if #colors > 0 then
        table.insert(warnings, Loca.Format(Loca.Keys.WARN_MISSING_COLORS, table.concat(colors, ", ")))
    end
    return warnings
end

--- Validates the Dependencies section of a preset
---@param dependencies ModDependency[]
---@return boolean isValid
---@return string? errorMessage
function PresetValidator.ValidateDependencies(dependencies)
    if not dependencies then
        return true -- Dependencies are optional
    end

    if type(dependencies) ~= "table" then return false, "Dependencies must be a table (array)" end

    ---@type string[]
    local missingMods = {}

    for _, depEntry in ipairs(dependencies) do
        for modUUID, modInfo in pairs(depEntry) do
            if not Ext.Mod.IsModLoaded(modUUID) then table.insert(missingMods, modInfo.ModName or modUUID) end
        end
    end

    if #missingMods > 0 then
        -- bg3-lint: allow BG3-EAGER-LOG -- One aggregated warning; warn calls are off by default at level 1.
        CPFWarn(1, "Preset has missing mod dependencies: %s", table.concat(missingMods, ", "))
    end

    return true
end

return PresetValidator
