---@type table<string, { UserId: integer, Message: string }> Character UUID to the newest unanswered question
local pending = {}
local PEER_ID_MASK = 0xffff0000
local UUID_LENGTH = 36
local YES = 1

---@param data { CharacterUuid: string, Message: string }
---@param userId integer
NetChannels.CCConfirmation:SetHandler(function(data, userId)
    if Osi.GetReservedUserID(data.CharacterUuid) ~= (userId & PEER_ID_MASK) | 1 then
        CPFWarn(0, "CC confirmation refused: user %d does not control %s", userId, data.CharacterUuid)
        NetChannels.CCConfirmation:SendToClient({ Confirmed = false }, userId)
        return
    end
    pending[data.CharacterUuid] = { UserId = userId, Message = data.Message }
    Osi.OpenMessageBoxYesNo(data.CharacterUuid, data.Message)
end)

Ext.Osiris.RegisterListener("MessageBoxYesNoClosed", 3, "after", function(character, message, result)
    local uuid = character:sub(-UUID_LENGTH)
    local question = pending[uuid]
    -- Ignore other mods' boxes and questions that a newer one replaced.
    if not question or question.Message ~= message then return end
    pending[uuid] = nil
    NetChannels.CCConfirmation:SendToClient({ Confirmed = result == YES }, question.UserId)
end)
