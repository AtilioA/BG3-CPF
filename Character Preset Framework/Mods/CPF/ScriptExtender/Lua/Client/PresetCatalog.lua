--- Shares the host's preset catalog. The host client sends its records to the server whenever the
--- UI preset list refreshes; the server relays them, and guest clients use them instead of their own.
local State = Ext.Require("Client/UI/State.lua")

State.Presets:Subscribe(function()
    -- Client-side, IsHost means this client runs the server (the host or its split-screen player)
    if Ext.Net.IsHost() then
        NetChannels.PresetCatalog:SendToServer({ Records = PresetRegistry.GetAll() })
    end
end)

NetChannels.PresetCatalog:SetHandler(function(data)
    if Ext.Net.IsHost() then
        return
    end

    local selected = State.SelectedPreset:GetValue()
    PresetRegistry.ReplaceAll(data.Records)
    State:RefreshPresets()
    -- Rebind the detail pane and its Apply button without leaving Create or Import.
    if selected and selected.preset then
        State.SelectedPreset:OnNext(PresetRegistry.Get(selected.preset._id))
    end
end)

Ext.Events.SessionLoaded:Subscribe(function()
    if not Ext.Net.IsHost() then
        NetChannels.PresetCatalog:SendToServer({})
    end
end)
