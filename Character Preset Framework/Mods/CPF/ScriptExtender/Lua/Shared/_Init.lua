-- setmetatable(Mods.CPF, { __index = Mods.VolitionCabinet })

---Ext.Require files at the path
---@param path string
---@param files string[]
function RequireFiles(path, files)
    for _, file in pairs(files) do
        Ext.Require(string.format("%s%s.lua", path, file))
    end
end

local function updateLoca()
    local replacements = {
        ["&lt;"] = "<",
        ["&gt;"] = ">",
    }
    for _, file in ipairs({ "CPF_English.loca" }) do
        local fileName = string.format("Localization/English/%s.xml", file)
        local contents = Ext.IO.LoadFile(fileName, "data")

        if not contents then return end

        for line in string.gmatch(contents, "([^\r\n]+)\r*\n") do
            local handle, value = string.match(line, '<content contentuid="(%w+)".->(.+)</content>')
            if type(handle) == "string" and type(value) == "string" then
                local replaced = string.gsub(value, "&[lg]t;", replacements)
                Ext.Loca.UpdateTranslatedString(handle, replaced)
            end
        end
    end
end

if Ext.Debug.IsDeveloperMode() then updateLoca() end

RequireFiles("Shared/", {
    "NetChannels/_Init",
    "Helpers/_Init",
    "Validation/_Init",
    "Presets/_Init",
    "API",
})
