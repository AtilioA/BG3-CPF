---Server-side handler for RequestDreamGuardians

local PEER_ID_MASK = 0xffff0000
local HOST_USER_INDEX = 1

---@class DreamGuardianData
---@field AvatarName string
---@field Data PresetData

---@param templateId Guid
---@return ResourceCompanionPreset|nil
local function findCompanionPreset(templateId)
    ---@type Guid[]
    local companionPresetGuids = Ext.StaticData.GetAll("CompanionPreset")
    for _, guid in ipairs(companionPresetGuids) do
        local companionPreset = Ext.StaticData.Get(guid, "CompanionPreset") --[[@as ResourceCompanionPreset?]]
        if companionPreset and companionPreset.RootTemplate == templateId then return companionPreset end
    end
    return nil
end

---The guardian has no CharacterCreationStats, so race and body come from its CompanionPreset
---@param guardianUuid Guid
---@return PresetData|nil
local function extractGuardianData(guardianUuid)
    local guardian = Ext.Entity.Get(guardianUuid)
    if not guardian then
        CPFWarn(1, "Dream Guardian %s not found", guardianUuid)
        return nil
    end

    local data = CCA.ExtractFromEntity(guardian)
    if not data or not data.CCAppearance then
        CPFWarn(1, "Dream Guardian %s has no CharacterCreationAppearance", guardianUuid)
        return nil
    end

    local serverCharacter = guardian.ServerCharacter
    if not serverCharacter then
        CPFWarn(1, "Dream Guardian %s has no ServerCharacter", guardianUuid)
        return nil
    end

    local companionPreset = findCompanionPreset(serverCharacter.Template.Id)
    if not companionPreset then
        CPFWarn(1, "Dream Guardian %s has no matching CompanionPreset", guardianUuid)
        return nil
    end

    data.CCStats = {
        BodyShape = companionPreset.BodyShape,
        BodyType = companionPreset.BodyType,
        Race = companionPreset.RaceUuid,
        SubRace = companionPreset.SubRaceUuid,
    }
    return data
end

---One user can reserve several avatars, for example a host who took over a guest's avatar
---@param _ table Empty request from the client
---@param userId integer Packed network user id: (peerId << 16) | userIndex
---@return { Guardians: DreamGuardianData[] } response
local function handleDreamGuardians(_, userId)
    -- Osiris user id of this peer
    local osirisUserId = (userId & PEER_ID_MASK) | HOST_USER_INDEX

    local guardians = {}
    for _, row in ipairs(Osi.DB_GLO_DaisyDreams_Relationships:Get(nil, nil)) do
        local avatar, guardian = row[1], row[2]
        if Osi.GetReservedUserID(avatar) == osirisUserId then
            -- Database values have a template prefix
            local avatarUuid = VCFormat:Guid(tostring(avatar))
            local avatarEntity = Ext.Entity.Get(avatarUuid)
            local data = avatarEntity and extractGuardianData(VCFormat:Guid(tostring(guardian)))
            if data and avatarEntity then
                local displayName = avatarEntity.DisplayName
                if displayName then
                    table.insert(guardians, {
                        AvatarName = Ext.Loca.GetTranslatedString(displayName.NameKey.Handle.Handle),
                        Data = data,
                    })
                else
                    CPFWarn(1, "Avatar %s has no DisplayName", avatarUuid)
                end
            end
        end
    end
    return { Guardians = guardians }
end

NetChannels.RequestDreamGuardians:SetRequestHandler(handleDreamGuardians)
