local mod = Ext.Mod.GetMod(ModuleUUID)
local MODVERSION = mod and mod.Info.ModVersion

if MODVERSION == nil then
    CPFPrint(0, "Character Preset Framework loaded (version unknown)")
else
    table.remove(MODVERSION)

    local versionNumber = table.concat(MODVERSION, ".")
    CPFPrint(0, "Character Preset Framework (client) version " .. versionNumber .. " loaded")
end

Ext.Events.ResetCompleted:Subscribe(function()
    -- CPFDebug(0, "Reset completed, dumping CCA")
    -- CPFDumpCCA(1, _C().CharacterCreationAppearance)
    -- PresetExamples.TestRoundTrip(_C())
end)

RequireFiles("Client/NetChannels/", {
    "_Init",
})

RequireFiles("Client/", {
    "CCPresetApplier",
    "CCChangePrompt",
})

RequireFiles("Client/UI/", {
    "_Init",
})

RequireFiles("Client/Helpers/", {
    "_Init",
})

RequireFiles("Client/", {
    "SubscribedEvents",
    "PresetCatalog",
})
