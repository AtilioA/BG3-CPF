---@type fun(confirmed: boolean)?
local onAnswer

NetChannels.CCConfirmation:SetHandler(function(data)
    local callback = onAnswer
    onAnswer = nil
    if callback then callback(data.Confirmed) end
end)

--- Ask the player in the game's own message box.
---@param message string
---@param callback fun(confirmed: boolean)
function RequestCCConfirmation(message, callback)
    onAnswer = callback
    NetChannels.CCConfirmation:SendToServer({ CharacterUuid = _C().Uuid.EntityUuid, Message = message })
end
