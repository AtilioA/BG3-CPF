-- setmetatable(Mods.CPF, { __index = Mods.VolitionCabinet })

---Ext.Require files at the path
---@param path string
---@param files string[]
function RequireFiles(path, files)
    for _, file in pairs(files) do
        Ext.Require(string.format("%s%s.lua", path, file))
    end
end

RequireFiles("Server/", {
    "Helpers/_Init",
    "EventHandlers",
    "SubscribedEvents",
    "NetChannels/_Init",
})

local MODINFO = Ext.Mod.GetMod(ModuleUUID)
local MODVERSION = nil
if MODINFO then MODVERSION = MODINFO.Info.ModVersion end

if MODVERSION == nil then
    CPFPrint(0, "Character Preset Framework loaded (version unknown)")
else
    table.remove(MODVERSION)

    local versionNumber = table.concat(MODVERSION, ".")
    CPFPrint(0, "Character Preset Framework version " .. versionNumber .. " loaded")
end

SubscribedEvents:SubscribeToEvents()
