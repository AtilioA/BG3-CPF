---@class PresetValidator
--- Coordinates validation of preset objects by delegating to registered validators
PresetValidator = {}

--- Validates a preset object structure
---@param preset Preset|table
---@return boolean isValid
---@return string? errorMessage
function PresetValidator.Validate(preset)
    -- Type checking
    if type(preset) ~= "table" then
        return false, "Preset must be a table"
    end

    -- Check required top-level fields
    local requiredFields = {
        { name = "_id",           type = "string", allowEmpty = false },
        { name = "SchemaVersion", type = "string", allowEmpty = false },
        { name = "Name",          type = "string", allowEmpty = false },
        { name = "Author",        type = "string", allowEmpty = true },
        { name = "Version",       type = "string", allowEmpty = false },
        { name = "Data",          type = "table",  allowEmpty = false },
    }

    -- Validate top-level structure
    local isValid, err = PresetValidator.ValidateTopLevel(preset, requiredFields)
    if not isValid then
        return false, err
    end

    -- Delegate to specialized validators for the Data section
    local dataValid, dataErr = PresetValidator.ValidateData(preset.Data)
    if not dataValid then
        return false, dataErr
    end

    -- Validate dependencies
    return PresetValidator.ValidateDependencies(preset.Dependencies)
end

--- Validates top-level preset fields
---@param preset table
---@param requiredFields table[]
---@return boolean isValid
---@return string? errorMessage
function PresetValidator.ValidateTopLevel(preset, requiredFields)
    for _, field in ipairs(requiredFields) do
        local value = preset[field.name]
        local valueType = type(value)

        if value == nil then
            return false, string.format("Missing required field: '%s'", field.name)
        end

        -- Handle userdata that should be treated as tables
        if valueType == "userdata" and field.type == "table" then
            local success = pcall(function() return Ext.Json.Stringify(value) and true end)
            if not success then
                return false, string.format("Field '%s' could not be converted to a table", field.name)
            end
        elseif valueType ~= field.type then
            return false, string.format("Field '%s' must be of type '%s', got '%s'",
                field.name, field.type, valueType)
        end

        if not field.allowEmpty and value == "" then
            return false, string.format("Field '%s' cannot be empty", field.name)
        end
    end

    return true
end

--- Validates the Data section of a preset using registered validators
---@param data PresetData
---@return boolean isValid
---@return string? errorMessage
function PresetValidator.ValidateData(data)
    if not data or not data.CCAppearance or not data.CCStats then
        return false, "Preset.Data cannot be nil"
    end

    ---@type CCAData
    local appearanceData = data.CCAppearance
    local statsData = data.CCStats

    -- Validate CCStats if present
    if statsData then
        if type(statsData) ~= "table" then
            return false, "Data.CCStats must be a table"
        end
        -- TODO: validate CCStats: BodyShape, BodyType, Race, Subrace
    end

    -- Validate UUID fields
    local uuidFields = {
        { name = "EyeColor",       required = false },
        { name = "HairColor",      required = false },
        { name = "SecondEyeColor", required = false },
        { name = "SkinColor",      required = false },
        { name = "AccessorySet",   required = false },
        { name = "Icon",           required = false },
        { name = "field_98",       required = false }
    }

    for _, field in ipairs(uuidFields) do
        local value = appearanceData[field.name]
        if value ~= nil then
            local isValid, err = UuidValidator.ValidateUuidField(value, "Data." .. field.name, true)
            if not isValid then
                return false, err
            end
        elseif field.required then
            return false, string.format("Missing required field: 'Data.%s'", field.name)
        end
    end

    -- Use registered validators for other fields
    for fieldName, validator in pairs(ValidatorRegistry.GetAllValidators()) do
        if appearanceData[fieldName] ~= nil then
            local isValid, err = validator(appearanceData[fieldName], "Data." .. fieldName)
            if not isValid then
                return false, err
            end
        end
    end

    return true
end

-- Match PresetInspector: character-specific and shared visuals use different banks.
local function resolveVisual(uuid)
    return Ext.StaticData.Get(uuid, "CharacterCreationAppearanceVisual")
        or Ext.StaticData.Get(uuid, "CharacterCreationSharedVisual")
end

--- Visual availability depends on the current load order, not the preset format.
--- Check only when collecting warnings, never during import or registry validation.
---@param preset Preset
---@return string? warning
function PresetValidator.GetVisualWarning(preset)
    local appearance = preset and preset.Data and preset.Data.CCAppearance
    local visuals = appearance and appearance.Visuals
    if type(visuals) ~= "table" or not Ext.StaticData or not Ext.StaticData.Get then return nil end

    local seen, unresolved = {}, {}
    for _, uuid in ipairs(visuals) do
        local id = UuidValidator.IsValidUuid(uuid) and uuid:lower()
        if id and id ~= Constants.NULL_UUID and not seen[id] then
            seen[id] = true
            -- An unavailable bank is not evidence that the visual is missing.
            local ok, visual = pcall(resolveVisual, id)
            if ok and visual == nil then
                table.insert(unresolved, id)
            end
        end
    end

    if #unresolved == 0 then return nil end
    return Loca.Format(Loca.Keys.WARN_UNRESOLVED_VISUALS, #unresolved, unresolved[1])
end

--- Validates the Dependencies section of a preset
---@param dependencies ModDependency[]
---@return boolean isValid
---@return string? errorMessage
function PresetValidator.ValidateDependencies(dependencies)
    if not dependencies then
        return true -- Dependencies are optional
    end

    if type(dependencies) ~= "table" then
        return false, "Dependencies must be a table (array)"
    end

    local missingMods = {}

    for _, depEntry in ipairs(dependencies) do
        for modUUID, modInfo in pairs(depEntry) do
            if not Ext.Mod.IsModLoaded(modUUID) then
                table.insert(missingMods, modInfo.ModName or modUUID)
            end
        end
    end

    if #missingMods > 0 then
        CPFWarn(1, string.format("Preset has missing mod dependencies: %s", table.concat(missingMods, ", ")))
    end

    return true
end

return PresetValidator
