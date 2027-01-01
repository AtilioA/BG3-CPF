-- FIXME: remove client-side code from here (dummy-related)
-- Also decouple unrelated things

CCA = {}

--- Returns whether the client is currently in the Character Creation level
---@return boolean
-- bg3-lint: allow BG3-MOVABLE -- Shared CCA.ExtractData calls it on both sides; returns false on server.
function CCA.IsInCC()
    if Ext.IsServer() then return false end
    -- _C() is nil while the player controls no character.
    local character = _C()
    local level = character and character.Level
    if not level then return false end
    return level.LevelName == "SYS_CC_I"
end

--- Returns the player's CC Dummy entity if in CC
---@return EntityHandle|nil
function CCA.GetCCDummy()
    if not CCA.IsInCC() then return nil end
    -- The Dream Guardian's dummy has ClientCCCompanionDefinition instead. Not tested in multiplayer.
    return Ext.Entity.GetAllEntitiesWithComponent("ClientCCBaseDefinitionState")[1]
end

--- Return whether entity has a dummy in CC/Mirror
---@param entity EntityHandle
---@return boolean
function CCA.HasDummy(entity)
    if not entity then return false end
    if not entity.CCState then return false end
    return entity.CCState.HasDummy
end

--- Extracts data from the Character Creation Dummy
---@return PresetData|nil
function CCA.ExtractFromCC()
    local dummy = CCA.GetCCDummy()
    if not dummy or not dummy.ClientCCDummyDefinition then
        CPFDebug(1, "CCA.ExtractFromCC: No CC dummy found")
        return nil
    end

    local def = dummy.ClientCCDummyDefinition
    if not def then
        CPFWarn(1, "Dummy has no ClientCCDummyDef")
        return nil
    end

    local stats = {
        BodyShape = def.BodyShape,
        BodyType = def.BodyType,
        Race = def.Race,
        SubRace = def.Subrace or "",
        -- Origin = def.Origin,
    }

    local appearance = nil
    if def.Visual then appearance = Table.deepcopy(def.Visual) end

    local result = {
        CCStats = stats,
        CCAppearance = appearance,
    }
    ---@cast result PresetData
    return result
end

--- Extracts data from a Mirror Dummy
---@param entity EntityHandle
---@return PresetData|nil
-- bg3-lint: allow BG3-MOVABLE -- Shared CCA.ExtractData calls it on both sides; guarded on server.
function CCA.ExtractFromMirror(entity)
    if Ext.IsServer() then
        CPFWarn(1, "Trying to get dummy appearance on server!")
        return nil
    end

    local dummy = DummyClient.GetDummyForEntity(entity)
    if not dummy or not dummy.ClientCCDummyDefinition then
        CPFDebug(1, "CCA.ExtractFromMirror: No dummy found for entity %s", entity.Uuid.EntityUuid)
        return nil
    end

    local def = dummy.ClientCCDummyDefinition
    if not def then
        CPFWarn(1, "Dummy has no ClientCCDummyDef")
        return nil
    end

    local stats = {
        BodyShape = def.BodyShape,
        BodyType = def.BodyType,
        Race = def.Race,
        SubRace = def.Subrace or "",
    }

    local appearance = nil
    if def.Visual then appearance = Table.deepcopy(def.Visual) end

    local result = {
        CCStats = stats,
        CCAppearance = appearance,
    }
    ---@cast result PresetData
    return result
end

--- Extracts data from a regular Gameplay Entity
---@param entity EntityHandle
---@param warnOnMissingStats boolean? Only warn if true (use for preset creation, not reads/comparisons)
---@return PresetData|nil
function CCA.ExtractFromEntity(entity, warnOnMissingStats)
    if not entity then return nil end

    local stats = entity.CharacterCreationStats
    if not stats and warnOnMissingStats then CPFWarn(1, "Entity has no CharacterCreationStats") end

    local ccStats = nil
    if stats then
        ccStats = {
            BodyShape = stats.BodyShape,
            BodyType = stats.BodyType,
            Race = stats.Race,
            SubRace = stats.SubRace,
        }
    end

    local appearance = entity.CharacterCreationAppearance
    local ccAppearance = nil
    if appearance then ccAppearance = Table.deepcopy(appearance) end

    local result = {
        CCStats = ccStats,
        CCAppearance = ccAppearance,
    }
    ---@cast result PresetData
    return result
end

--- Resolves character creation stats for an entity.
--- Uses ExtractData first so mirror/CC contexts are also supported.
---@param entity EntityHandle|nil
---@return CCStats|CharacterCreationStatsComponent|nil
function CCA.ResolveCharacterStats(entity)
    if not entity then return nil end

    local data = CCA.ExtractData(entity)
    if data and data.CCStats then return data.CCStats end

    if entity.CharacterCreationStats then return entity.CharacterCreationStats end

    return nil
end

--- Main entry point to extract data from any source (CC, Mirror, or Entity)
---@param entity EntityHandle
---@param warnOnMissingStats boolean? Passed to ExtractFromEntity; only warn for preset-creation paths
---@return PresetData|nil
function CCA.ExtractData(entity, warnOnMissingStats)
    -- Case 1: Character Creation
    if CCA.IsInCC() then
        CPFDebug(1, "CCA.ExtractData: Extracting from CC Dummy")
        return CCA.ExtractFromCC()
    end

    -- Case 2: Mirror (Has Dummy)
    if CCA.HasDummy(entity) then
        CPFDebug(1, "CCA.ExtractData: Extracting from Mirror Dummy")
        return CCA.ExtractFromMirror(entity)
    end

    -- Case 3: Regular Entity
    CPFDebug(1, "CCA.ExtractData: Extracting from Entity")
    return CCA.ExtractFromEntity(entity, warnOnMissingStats)
end

-- Deprecated: Use CCA.ExtractData instead
function CCA.CopyCharacterCreationAppearance(entity)
    local data = CCA.ExtractData(entity)
    return data and data.CCAppearance
end

---@param entity EntityHandle
---@param index integer
---@return CharacterCreationAppearanceMaterialSetting?
local function currentMaterial(entity, index)
    local target = entity.CharacterCreationAppearance
    local row = target and target.Elements[index]
    if not row then return nil end
    return Table.deepcopy(row) --[[@as CharacterCreationAppearanceMaterialSetting]]
end

-- Honor only explicit indices. Neither a slot number nor a shared passive distinguishes tattoos from scales.
---@param entity EntityHandle
---@param appearance CCAData Modified in place
---@param keep integer[]
---@return string? reason
local function keepCurrentMaterials(entity, appearance, keep)
    if type(keep) ~= "table" then return "keepMaterials must be an array" end
    local rows = appearance.Elements or {}
    for _, index in ipairs(keep) do
        local row = rows[index] and currentMaterial(entity, index)
        if not row then return Loca.Format(Loca.Keys.WARN_NO_CURRENT_MATERIAL, tostring(index)) end
        rows[index] = row
    end
    return nil
end

--- Skip content that is not installed. Elements is positional, so a skipped row takes the character's own.
---@param entity EntityHandle
---@param appearance CCAData Modified in place
local function skipMissingContent(entity, appearance)
    local visuals, materials = PresetValidator.GetMissingContent(appearance)
    for i = #visuals, 1, -1 do
        CPFPrint(1, "Skipped visual that is not installed: %s", table.remove(appearance.Visuals, visuals[i]))
    end
    for _, index in ipairs(materials) do
        CPFPrint(1, "Skipped material #%d that is not installed: %s", index, appearance.Elements[index].Material)
        appearance.Elements[index] = currentMaterial(entity, index) or appearance.Elements[index]
    end
end

--- Applies preset data (appearance + stats) to a character entity and broadcasts to client
--- @param charEntity EntityHandle
--- @param presetData PresetData - Contains CCStats and CCAppearance
--- @param applyStats boolean? Apply preset CCStats (race/body) to the entity. Photography-only; may break saves.
--- @param keepMaterials? integer[] 1-based material rows to keep from the target
--- @return boolean accepted
--- @return string? reason
function CCA.ApplyPresetData(charEntity, presetData, applyStats, keepMaterials)
    CPFPrint(2, "Applying preset data to character %s", VCLoca:GetDisplayName(charEntity))

    if not presetData or not presetData.CCAppearance then return false, "PresetData is missing CCAppearance" end

    presetData = Table.deepcopy(presetData) --[[@as PresetData]]
    local appearance = presetData.CCAppearance
    if keepMaterials then
        local reason = keepCurrentMaterials(charEntity, appearance, keepMaterials)
        if reason then return false, reason end
    end
    skipMissingContent(charEntity, appearance)

    local target = charEntity.CharacterCreationAppearance
    if target then
        ---@type table<any, any>, table<string, any>
        local targetFields, fields = target, appearance
        for k, v in pairs(fields) do
            -- pcall: the server component lacks some preset fields, such as Icon, and raises on write.
            local success, err = pcall(function()
                targetFields[k] = v
            end)
            if not success then CPFPrint(2, "Failed to set property %s on CCA: %s", k, tostring(err)) end
        end
    end

    -- Send preset data to client to apply to dummy (only on server)
    if Ext.IsServer() then
        NetChannels.ApplyCCAToClientDummy:Broadcast({
            PresetData = presetData,
            ApplyStats = applyStats or false,
        })
        CPFPrint(2, "Sent preset data to client for dummy application")
    end
    return true
end
