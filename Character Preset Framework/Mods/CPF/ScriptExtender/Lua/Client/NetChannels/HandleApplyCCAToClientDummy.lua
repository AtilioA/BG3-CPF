---Client-side handler for applying preset data to client dummies

-- Thanks rakor and Skiz for this!
local REFRESH_DUMMY_TICKS = 10
local PANEL_CHILD_PATH = { 1, 1, 24, 1 }

local function refreshMirrorDummy()
    -- Doesn't seem to work in CC!
    VCTimer:OnTicks(REFRESH_DUMMY_TICKS, function()
        CPFPrint(2, "Refreshing CC dummy")
        Ext.UI.Defer(function()
            local root = Ext.UI.GetRoot()
            if not root then return end
            local panel = root
            for _, index in ipairs(PANEL_CHILD_PATH) do
                local child = panel:Child(index)
                if not child then return end
                panel = child --[[@as NoesisFrameworkElement]]
            end
            local command = panel:GetProperty("StartCharacterCreation") --[[@as NoesisBaseCommand?]]
            if command then command:Execute() end
        end)
    end)
end

--- Get all relevant dummy entities (from CCChangeAppearanceDefinition and ClientCCDummyDefinition)
---@return EntityHandle[] dummyEntities
local function GetDummyEntities()
    local dummies = {}

    -- Get all CCChangeAppearanceDefinition entities
    local ccChangeAppearanceEntities = Ext.Entity.GetAllEntitiesWithComponent("CCChangeAppearanceDefinition")
    if ccChangeAppearanceEntities then
        for _, entity in ipairs(ccChangeAppearanceEntities) do
            table.insert(dummies, entity)
        end
    end

    -- Get ClientCCDummyDefinition entity (specifically index 2?)
    local ccDummyEntities = Ext.Entity.GetAllEntitiesWithComponent("ClientCCDummyDefinition")
    if ccDummyEntities and ccDummyEntities[2] then table.insert(dummies, ccDummyEntities[2]) end

    return dummies
end

---@class DummyStatsSource
---@field BodyShape integer?
---@field BodyType integer?
---@field Race string?
---@field Subrace string?

--- Build CCStats from a definition that carries race and body fields.
---@param def DummyStatsSource|nil
---@return CCStats|nil
local function StatsFromDefinition(def)
    if def == nil then return nil end
    local bodyShape = def.BodyShape
    local bodyType = def.BodyType
    local race = def.Race
    local subrace = def.Subrace
    if bodyShape == nil or bodyType == nil or race == nil or subrace == nil then return nil end
    return {
        BodyShape = bodyShape,
        BodyType = bodyType,
        Race = race,
        SubRace = subrace,
    }
end

--- Extract CCStats-compatible stats from a dummy entity
---@param entity EntityHandle
---@return CCStats|nil
local function ExtractDummyStats(entity)
    -- Try ClientCCDummyDefinition first
    if entity.ClientCCDummyDefinition then
        local stats = StatsFromDefinition(entity.ClientCCDummyDefinition --[[@as DummyStatsSource]])
        if stats then return stats end
    end

    -- Try ClientCCChangeAppearanceDefinition
    local clientChangeDef = entity.ClientCCChangeAppearanceDefinition
    if clientChangeDef and clientChangeDef.Definition then
        local stats = StatsFromDefinition(clientChangeDef.Definition --[[@as DummyStatsSource]])
        if stats then return stats end
    end

    -- Try CCChangeAppearanceDefinition
    local changeDef = entity.CCChangeAppearanceDefinition
    if changeDef and changeDef.Definition then
        local stats = StatsFromDefinition(changeDef.Definition --[[@as DummyStatsSource]])
        if stats then return stats end
    end

    return nil
end

--- Apply visuals to a dummy entity, trying all known paths
---@param entity EntityHandle
---@param ccaTable CharacterCreationAppearance
---@return integer successCount
---@return integer failCount
local function ApplyVisualsToDummy(entity, ccaTable)
    -- Define all possible paths to try for accessing the Visual component
    ---@type { name: string, getter: fun(e: EntityHandle): CharacterCreationAppearance? }[]
    local pathsToTry = {
        {
            name = "CCChangeAppearanceDefinition.Appearance.Visual",
            getter = function(e)
                return e.CCChangeAppearanceDefinition
                    and e.CCChangeAppearanceDefinition.Appearance
                    and e.CCChangeAppearanceDefinition.Appearance.Visual
            end,
        },
        {
            name = "CCChangeAppearanceDefinition.Definition.Visual",
            getter = function(e)
                return e.CCChangeAppearanceDefinition
                    and e.CCChangeAppearanceDefinition.Definition
                    and e.CCChangeAppearanceDefinition.Definition.Visual
            end,
        },
        {
            name = "ClientCCChangeAppearanceDefinition.Definition.Visual",
            getter = function(e)
                return e.ClientCCChangeAppearanceDefinition
                    and e.ClientCCChangeAppearanceDefinition.Definition
                    and e.ClientCCChangeAppearanceDefinition.Definition.Visual
            end,
        },
        {
            name = "ClientCCDummyDefinition.Visual",
            getter = function(e)
                return e.ClientCCDummyDefinition and e.ClientCCDummyDefinition.Visual
            end,
        },
    }

    local totalSuccessCount = 0
    local totalFailCount = 0
    local pathsAttempted = 0

    -- Try each path
    for _, path in ipairs(pathsToTry) do
        local visual = path.getter(entity)

        if visual then
            CPFPrint(2, "Found Visual at path: %s", path.name)
            pathsAttempted = pathsAttempted + 1

            -- Apply CCA table to this visual
            local copy = Table.deepcopy(ccaTable) --[[@as table<string, any>]]
            local target = visual --[[@as table<string, any>]]
            local successCount = 0
            local failCount = 0

            for k, v in pairs(copy) do
                -- pcall expects the native visual proxy to reject unknown or read-only fields.
                local success, err = pcall(function()
                    target[k] = v
                end)
                if success then
                    successCount = successCount + 1
                else
                    failCount = failCount + 1
                    CPFPrint(2, "Failed to set property %s on %s: %s", k, path.name, err)
                end
            end

            totalSuccessCount = totalSuccessCount + successCount
            totalFailCount = totalFailCount + failCount

            CPFPrint(2, "Path %s: %d succeeded, %d failed", path.name, successCount, failCount)
        end
    end

    if pathsAttempted == 0 then CPFPrint(2, "No valid Visual paths found on dummy entity") end

    return totalSuccessCount, totalFailCount
end

---@param presetStats CCStats
---@param dummyStats CCStats
local function LogCompatibilityWarnings(presetStats, dummyStats)
    local warnings = PresetCompatibility.CheckStats(presetStats, dummyStats)
    if #warnings == 0 then return end
    CPFPrint(2, "Compatibility warnings for dummy entity:")
    for _, warning in ipairs(warnings) do
        CPFPrint(2, "  - %s", warning)
    end
end

---@param entity EntityHandle
---@param presetData PresetData
---@return integer successCount
---@return integer failCount
local function ApplyPresetToDummy(entity, presetData)
    local dummyStats = ExtractDummyStats(entity)
    if presetData.CCStats and dummyStats and PresetCompatibility then
        LogCompatibilityWarnings(presetData.CCStats, dummyStats)
    end

    return ApplyVisualsToDummy(entity, presetData.CCAppearance)
end

---@class ApplyCCAToClientDummyData
---@field ApplyStats boolean?
---@field PresetData PresetData?

---Handles ApplyCCAToClientDummy messages from server
---@param data ApplyCCAToClientDummyData - Contains PresetData to apply
---@param userId integer
local function handleApplyCCAToClientDummy(data, userId)
    CPFPrint(2, "Received request to apply preset data to client dummy")

    local photoModeDummies = Ext.Entity.GetAllEntitiesWithComponent("PhotoModeDummy")
    if data.ApplyStats or (photoModeDummies and #photoModeDummies > 0) then
        -- Reload visuals (photography race/body swap or photo mode). Thanks Focus for the tip!
        Ext.System.ClientVisual.ReloadAllVisuals = true
    end
    local presetData = data.PresetData
    if not presetData then
        CPFPrint(2, "No PresetData provided in request")
        return
    end
    if not presetData.CCAppearance then
        CPFPrint(2, "PresetData is missing CCAppearance")
        return
    end

    -- Get all dummy entities
    local dummyEntities = GetDummyEntities()
    if #dummyEntities == 0 then
        CPFPrint(2, "No dummy entities found")
        return
    end

    -- Apply preset stats to dummies (photography race/body swap)
    if data.ApplyStats then CCStatsApplier.ApplyToDummies(dummyEntities, presetData.CCStats) end

    local totalSuccessCount = 0
    local totalFailCount = 0
    local entitiesProcessed = 0

    -- Process each dummy entity
    for _, entity in ipairs(dummyEntities) do
        local successCount, failCount = ApplyPresetToDummy(entity, presetData)
        totalSuccessCount = totalSuccessCount + successCount
        totalFailCount = totalFailCount + failCount

        if successCount > 0 or failCount > 0 then entitiesProcessed = entitiesProcessed + 1 end

        ::continue::
    end

    if entitiesProcessed == 0 then
        CPFPrint(2, "No compatible dummy entities found to apply visuals")
        return
    end

    CPFPrint(
        2,
        "Applied preset data to %d dummy entities: %d total succeeded, %d total failed",
        entitiesProcessed,
        totalSuccessCount,
        totalFailCount
    )
    refreshMirrorDummy()
end

local function initClientHandlers()
    NetChannels.ApplyCCAToClientDummy:SetHandler(handleApplyCCAToClientDummy)
end

initClientHandlers()
