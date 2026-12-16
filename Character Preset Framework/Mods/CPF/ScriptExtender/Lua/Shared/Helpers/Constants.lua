Constants = {}

local presetMod = Ext.Mod.GetMod("4fa17abe-993c-4e7e-ab2a-e7370b166ac9")
if presetMod then
    Constants.PRESET_SCHEMA = table.concat(presetMod.Info.ModVersion, ".")
else
    Constants.PRESET_SCHEMA = ""
end
Constants.NULL_UUID = "00000000-0000-0000-0000-000000000000"

return Constants
