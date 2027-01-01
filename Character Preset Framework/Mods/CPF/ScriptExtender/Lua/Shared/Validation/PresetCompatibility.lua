---@class PresetCompatibility
PresetCompatibility = {}

--- Checks if preset stats are compatible with target stats
---@param presetStats CCStats
---@param targetStats CCStats|CharacterCreationStatsComponent
---@return string[] warnings
function PresetCompatibility.CheckStats(presetStats, targetStats)
    local warnings = {}

    if not presetStats or not targetStats then return warnings end

    -- Check BodyShape
    if presetStats.BodyShape and targetStats.BodyShape and presetStats.BodyShape ~= targetStats.BodyShape then
        table.insert(
            warnings,
            Loca.Format(
                Loca.Keys.COMPAT_WARN_BODY_SHAPE,
                ValueSerializer.Serialize(presetStats.BodyShape, "BodyShape"),
                ValueSerializer.Serialize(targetStats.BodyShape, "BodyShape")
            )
        )
    end

    -- Check BodyType
    if presetStats.BodyType and targetStats.BodyType and presetStats.BodyType ~= targetStats.BodyType then
        table.insert(
            warnings,
            Loca.Format(
                Loca.Keys.COMPAT_WARN_BODY_TYPE,
                ValueSerializer.Serialize(presetStats.BodyType, "BodyType"),
                ValueSerializer.Serialize(targetStats.BodyType, "BodyType")
            )
        )
    end

    -- Check Race
    if presetStats.Race and targetStats.Race and presetStats.Race ~= targetStats.Race then
        table.insert(
            warnings,
            Loca.Format(
                Loca.Keys.COMPAT_WARN_RACE,
                ValueSerializer.Serialize(presetStats.Race, "Race"),
                ValueSerializer.Serialize(targetStats.Race, "Race")
            )
        )
    end

    -- Check SubRace
    if presetStats.SubRace and targetStats.SubRace and presetStats.SubRace ~= targetStats.SubRace then
        table.insert(
            warnings,
            Loca.Format(
                Loca.Keys.COMPAT_WARN_SUBRACE,
                ValueSerializer.Serialize(presetStats.SubRace, "Subrace"),
                ValueSerializer.Serialize(targetStats.SubRace, "Subrace")
            )
        )
    end

    return warnings
end

---@param id string?
---@return string? normalized nil when the ID is empty
local function normalizeId(id)
    if not id or id == "" or id == Constants.NULL_UUID then return nil end
    return id:lower()
end

---@type table<string, boolean>?
local offeredInCC

---@param race string?
---@param subRace string? nil matches any subrace
---@return string
local function raceKey(race, subRace)
    return string.format("%s|%s", race, subRace)
end

---@param race string?
---@param subRace string? nil matches any subrace
---@param stats CCStats|ResourceCharacterCreationPreset
---@return string
local function bodyKey(race, subRace, stats)
    return string.format("%s|%s|%s|%s", race, subRace, stats.BodyType, stats.BodyShape)
end

--- Every race and body that Character Creation has. Read once, because static data does not change in a session.
---@return table<string, boolean>
local function getOfferedInCC()
    if offeredInCC then return offeredInCC end

    offeredInCC = {}
    ---@type Guid[]
    local entryIds = Ext.StaticData.GetAll("CharacterCreationPreset")
    for _, id in ipairs(entryIds) do
        local entry = Ext.StaticData.Get(id, "CharacterCreationPreset") --[[@as ResourceCharacterCreationPreset]]
        local race, subRace = normalizeId(entry.RaceUUID), normalizeId(entry.SubRaceUUID)
        offeredInCC[raceKey(race)] = true
        offeredInCC[raceKey(race, subRace)] = true
        offeredInCC[bodyKey(race, nil, entry)] = true
        offeredInCC[bodyKey(race, subRace, entry)] = true
    end
    return offeredInCC
end

--- Checks if Character Creation can switch the player to the preset's race and body
---@param stats CCStats
---@return string? reason Why it cannot
function PresetCompatibility.CheckInCC(stats)
    local dummy = CCA.GetCCDummy()
    local current = dummy and dummy.ClientCCDummyDefinition
    if not current then return nil end

    local origin = Ext.StaticData.Get(current.Origin, "Origin") --[[@as ResourceOrigin?]]
    local offered = getOfferedInCC()
    local race, subRace = normalizeId(stats.Race), normalizeId(stats.SubRace)
    local changesRace = race ~= normalizeId(current.Race)
        or (subRace ~= nil and subRace ~= normalizeId(current.Subrace))
    if (changesRace and origin and origin.LockRace) or not offered[raceKey(race, subRace)] then
        return Loca.Get(Loca.Keys.CC_ERROR_RACE)
    end

    local changesBody = stats.BodyType ~= current.BodyType or stats.BodyShape ~= current.BodyShape
    local isBodyOffered = offered[bodyKey(race, subRace, stats)]
    if (changesBody and origin and origin.LockBody) or not isBodyOffered then
        return Loca.Get(Loca.Keys.CC_ERROR_BODY)
    end
    return nil
end

--- Describes the race and body changes that applying the preset in Character Creation makes
---@param stats CCStats
---@return string? changes nil when nothing changes
function PresetCompatibility.DescribeCCChanges(stats)
    local data = CCA.ExtractFromCC()
    if not data then return nil end

    local current = data.CCStats
    ---@type string[]
    local parts = {}
    if normalizeId(stats.Race) ~= normalizeId(current.Race) then
        table.insert(parts, ValueSerializer.Serialize(stats.Race, "Race"))
    end
    local subRace = normalizeId(stats.SubRace)
    if subRace and subRace ~= normalizeId(current.SubRace) then
        table.insert(parts, ValueSerializer.Serialize(stats.SubRace, "Subrace"))
    end
    if stats.BodyType ~= current.BodyType then
        table.insert(parts, ValueSerializer.Serialize(stats.BodyType, "BodyType"))
    end
    if stats.BodyShape ~= current.BodyShape then
        table.insert(parts, ValueSerializer.Serialize(stats.BodyShape, "BodyShape"))
    end
    if #parts == 0 then return nil end
    return Loca.Format(Loca.Keys.CC_WARN_BODY_CHANGE, table.concat(parts, ", "))
end

--- Checks if a preset is compatible with the target entity
---@param preset Preset
---@param targetEntity EntityHandle
---@return string[] warnings
function PresetCompatibility.Check(preset, targetEntity)
    local warnings = {}

    if not preset or not preset.Data or not preset.Data.CCStats then
        CPFWarn(0, "PresetCompatibility.Check: Preset is missing CCStats")
        return warnings
    end

    -- Character Creation can change race and body, so a mismatch alone is not a problem there.
    if CCA.IsInCC() then return { PresetCompatibility.CheckInCC(preset.Data.CCStats) } end

    local targetStats = CCA.ResolveCharacterStats(targetEntity)
    if not targetStats then return warnings end

    return PresetCompatibility.CheckStats(preset.Data.CCStats, targetStats)
end

--- Checks if required mods for a preset are loaded
---@param preset Preset
---@return string[] missingMods
function PresetCompatibility.CheckMods(preset)
    local missingMods = {}

    if not preset or not preset.Dependencies then return missingMods end

    for _, depEntry in ipairs(preset.Dependencies) do
        for modUUID, modInfo in pairs(depEntry) do
            if not Ext.Mod.IsModLoaded(modUUID) then
                ---@cast modInfo any
                table.insert(missingMods, string.format("%s (%s)", modInfo.Name or "Unknown Mod", modUUID))
            end
        end
    end

    return missingMods
end

return PresetCompatibility
