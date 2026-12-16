---@class PresetDiscovery
--- Service for discovering and loading character presets from mod files
PresetDiscovery = {}

-- Pattern for preset file paths
PresetDiscovery.SinglePresetPathPattern = "Mods/%s/CPF_preset.json"
PresetDiscovery.MultiPresetPathPattern = "Mods/%s/CPF_presets.json"
PresetDiscovery.DiscoveryCachePath = "CPF/preset_discovery_cache.json"
PresetDiscovery.DiscoveryCacheRevision = 1

local USER_SOURCE = "User"
local VERBOSE_DEBUG_LEVEL = 3
local NUMBERED_USER_PRESET_MAX_INDEX = 9

---@class PresetDiscoveryCacheEntry
---@field name string
---@field dir string
---@field single boolean
---@field multi boolean

---@param loadOrder string[]
---@return string identity
---@return Module[] modEntries
local function buildLoadOrderIdentity(loadOrder)
    ---@type string[]
    local parts = {}
    ---@type Module[]
    local modEntries = {}
    for i = 1, #loadOrder do
        local uuid = loadOrder[i]
        local modData = Ext.Mod.GetMod(uuid)
        local info = modData and modData.Info
        local ver = "0"
        if info and info.ModVersion and #info.ModVersion > 0 then ver = table.concat(info.ModVersion, ".") end
        parts[i] = uuid .. "@" .. ver
        if modData and info and info.Directory then modEntries[#modEntries + 1] = modData end
    end
    return table.concat(parts, ";"), modEntries
end

---@param identity string
---@return PresetDiscoveryCacheEntry[]|nil cachedMods
local function loadDiscoveryCache(identity)
    -- Expected error: LoadFile throws on an I/O failure.
    local okRead, content = pcall(Ext.IO.LoadFile, PresetDiscovery.DiscoveryCachePath, "user")
    if not okRead or not content or content == "" then return nil end
    -- Expected error: Parse throws on malformed JSON.
    local okParse, data = pcall(Ext.Json.Parse, content)
    if not okParse or type(data) ~= "table" then return nil end
    if data.revision ~= PresetDiscovery.DiscoveryCacheRevision or data.identity ~= identity then return nil end
    if type(data.mods) ~= "table" then return nil end
    return data.mods
end

---@param identity string
---@param cachedMods PresetDiscoveryCacheEntry[]
local function saveDiscoveryCache(identity, cachedMods)
    local payload = {
        revision = PresetDiscovery.DiscoveryCacheRevision,
        identity = identity,
        mods = cachedMods,
    }
    -- Expected error: SaveFile throws on an I/O failure.
    local ok, err = pcall(function()
        Ext.IO.SaveFile(PresetDiscovery.DiscoveryCachePath, Ext.Json.Stringify(payload, { Beautify = false }))
    end)
    if not ok then CPFDebug(VERBOSE_DEBUG_LEVEL, "Failed to save preset discovery cache: %s", tostring(err)) end
end

--- Loads a preset file
---@param filePath string The file path to load
---@param mode string The mode to load the file with
---@return Preset|nil preset The loaded preset, or nil if failed
function PresetDiscovery:_LoadAndLogPreset(filePath, mode)
    local preset, err = Preset.ImportFromFile(filePath, mode)

    if not preset then
        if err == JsonLayer.ErrorCodes.PARSE_ERROR or err == Preset.ErrorCodes.VALIDATION_ERROR then
            CPFWarn(0, "Failed to parse preset file: %s: %s", filePath, Preset.GetErrorMessage(err))
        else
            CPFDebug(VERBOSE_DEBUG_LEVEL, "Preset file not found: %s", filePath)
        end
        return nil
    end

    return preset
end

--- Loads an array of presets file
---@param filePath string The file path to load
---@param mode string The mode to load the file with
---@return table[]|nil rawPresets The loaded raw preset entries, or nil if failed
function PresetDiscovery:_LoadAndLogPresetArray(filePath, mode)
    local rawPresets, err = JsonLayer:Load(filePath, mode)

    if not rawPresets then
        if err == JsonLayer.ErrorCodes.PARSE_ERROR then
            CPFWarn(0, "Failed to parse preset file: %s: %s", filePath, Preset.GetErrorMessage(err))
        else
            CPFDebug(VERBOSE_DEBUG_LEVEL, "Preset file not found: %s", filePath)
        end
        return nil
    end

    if not Table.IsArray(rawPresets) then
        CPFWarn(0, "Failed to parse preset file: %s: preset array file is not a valid array", filePath)
        return nil
    end

    return rawPresets
end

--- Validates and registers a single preset
---@param preset Preset The preset to validate and register
---@param modName string The mod name for logging
---@param context string Additional context for logging (e.g., "index 1")
---@return boolean success Whether the preset was successfully registered
function PresetDiscovery:RegisterPreset(preset, modName, context)
    local success, regErr = PresetRegistry.Register(preset)
    if not success then
        CPFWarn(0, string.format("Failed to register preset %s from source '%s': %s", context, modName, regErr))
        return false
    end

    -- Add to index (for all presets, mod or user)
    local source = modName
    if modName == USER_SOURCE then source = USER_SOURCE end
    local filename = "" -- Mod presets don't have user-accessible filenames
    PresetIndex.AddEntry(filename, preset._id, source)

    CPFPrint(1, "Loaded preset '%s' from mod '%s' %s", preset.Name, modName, context)
    return true
end

--- Loads and registers a single preset file
---@param modName string The mod name
---@param modDir string The mod directory
---@return integer count Number of presets loaded (0 or 1)
function PresetDiscovery:_LoadSinglePreset(modName, modDir)
    local filePath = string.format(self.SinglePresetPathPattern, modDir)
    local preset = self:_LoadAndLogPreset(filePath, "data")

    if not preset then return 0 end

    CPFPrint(1, "Found CPF_preset.json in mod '%s'", modName)

    if self:RegisterPreset(preset, modName, "") then return 1 end

    return 0
end

--- Loads and registers multiple presets from an array file
---@param modName string The mod name
---@param modDir string The mod directory
---@return integer count Number of presets loaded
function PresetDiscovery:_LoadMultiplePresets(modName, modDir)
    local filePath = string.format(self.MultiPresetPathPattern, modDir)
    local rawPresets = self:_LoadAndLogPresetArray(filePath, "data")

    if not rawPresets then return 0 end

    CPFPrint(1, "Found CPF_presets.json in mod '%s'", modName)

    local loadedCount = 0
    for i, rawPreset in ipairs(rawPresets) do
        local preset, err = Preset.FromTable(rawPreset)
        if preset then
            if self:RegisterPreset(preset, modName, string.format("(index %d)", i)) then
                loadedCount = loadedCount + 1
            end
        else
            CPFWarn(0, "Failed to parse preset file %s index %d: %s", filePath, i, Preset.GetErrorMessage(err))
        end
    end

    return loadedCount
end

--- Tries to load and register presets for a specific mod
---@param modData Module|nil The mod data from Ext.Mod.GetMod()
---@return integer count Number of presets loaded from this mod
function PresetDiscovery:LoadPresetsForMod(modData)
    if not modData or not modData.Info or not modData.Info.Directory then
        CPFWarn(1, "Invalid mod data provided to LoadPresetsForMod")
        return 0
    end

    local modName = modData.Info.Name or modData.Info.Directory
    local modDir = modData.Info.Directory

    CPFDebug(VERBOSE_DEBUG_LEVEL, "Checking mod '%s' for presets...", modName)

    local loadedCount = 0
    loadedCount = loadedCount + self:_LoadSinglePreset(modName, modDir)
    loadedCount = loadedCount + self:_LoadMultiplePresets(modName, modDir)

    if loadedCount > 0 then CPFPrint(1, "Loaded %d preset(s) from mod '%s'", loadedCount, modName) end

    return loadedCount
end

---@param self PresetDiscovery
---@param filename string
---@param preset Preset
---@param index integer
---@return boolean registered
local function registerNumberedPreset(self, filename, preset, index)
    if PresetRegistry.Get(preset._id) then
        CPFDebug(2, "Preset %s already loaded, skipping numbered file %s", preset._id, filename)
        return false
    end

    if not self:RegisterPreset(preset, USER_SOURCE, string.format("(Numbered: %01d)", index)) then return false end

    -- RegisterPreset ran before the numbered file was linked to its index entry.
    if PresetIndex.AddEntry(filename, preset._id, USER_SOURCE) then PresetRegistry.UpdateIndexData(preset._id) end

    return true
end

--- Loads and registers numbered user presets (preset_0.json to preset_9.json)
---@return integer count Number of presets loaded
function PresetDiscovery:_LoadNumberedUserPresets()
    CPFPrint(1, "Scanning for numbered user presets (preset_0 to preset_9)...")

    local loadedCount = 0

    -- Scan from 0 to 9
    for i = 0, NUMBERED_USER_PRESET_MAX_INDEX do
        local filename = string.format("CPF/preset_%01d.json", i)
        local preset = self:_LoadAndLogPreset(filename, "user")

        if not preset then
            CPFPrint(1, "No numbered user preset found at %s; stopping scan", filename)
            break
        end

        if registerNumberedPreset(self, filename, preset, i) then loadedCount = loadedCount + 1 end
    end

    if loadedCount > 0 then CPFPrint(2, "Loaded %d numbered user preset(s)", loadedCount) end

    return loadedCount
end

---@param self PresetDiscovery
---@param cachedMods PresetDiscoveryCacheEntry[]
---@return integer count
local function loadCachedMods(self, cachedMods)
    local count = 0
    for i = 1, #cachedMods do
        local entry = cachedMods[i]
        if entry and entry.dir then
            local modName = entry.name or entry.dir
            if entry.single then count = count + self:_LoadSinglePreset(modName, entry.dir) end
            if entry.multi then count = count + self:_LoadMultiplePresets(modName, entry.dir) end
        end
    end
    return count
end

---@param self PresetDiscovery
---@param modEntries Module[]
---@return integer count
---@return PresetDiscoveryCacheEntry[] discoveredMods
local function discoverMods(self, modEntries)
    local count = 0
    ---@type PresetDiscoveryCacheEntry[]
    local discoveredMods = {}
    for i = 1, #modEntries do
        local modData = modEntries[i]
        local modName = modData.Info.Name or modData.Info.Directory
        local modDir = modData.Info.Directory
        local singleCount = self:_LoadSinglePreset(modName, modDir)
        local multiCount = self:_LoadMultiplePresets(modName, modDir)
        local modCount = singleCount + multiCount
        if modCount > 0 then
            CPFPrint(1, "Loaded %d preset(s) from mod '%s'", modCount, modName)
            count = count + modCount
            discoveredMods[#discoveredMods + 1] = {
                name = modName,
                dir = modDir,
                single = singleCount > 0,
                multi = multiCount > 0,
            }
        end
    end
    return count, discoveredMods
end

---@param self PresetDiscovery
---@param registryEntries PresetIndexEntry[]
---@return integer count
local function loadIndexedUserPresets(self, registryEntries)
    local count = 0
    for _, entry in ipairs(registryEntries) do
        -- Load all presets, including archived ones
        -- The UI will filter based on the index's legacy `hidden` field.
        local preset = self:_LoadAndLogPreset(entry.filename, "user")
        if preset and self:RegisterPreset(preset, USER_SOURCE, "(Indexed)") then count = count + 1 end
    end
    return count
end

--- Loads all presets from all mods in the load order AND user presets from registry
---@return integer totalCount Total number of presets loaded
function PresetDiscovery:LoadPresets()
    CPFPrint(1, "Starting preset discovery...")

    local totalCount = 0
    local loadOrder = Ext.Mod.GetLoadOrder()

    if not loadOrder then
        CPFWarn(0, "Failed to get mod load order")
    else
        local identity, modEntries = buildLoadOrderIdentity(loadOrder)
        local cachedMods = loadDiscoveryCache(identity)
        if cachedMods then
            totalCount = totalCount + loadCachedMods(self, cachedMods)
        else
            local discoveredCount, discoveredMods = discoverMods(self, modEntries)
            totalCount = totalCount + discoveredCount
            saveDiscoveryCache(identity, discoveredMods)
        end
    end

    -- Load User Presets from Registry (including archived ones)
    CPFPrint(1, "Loading user presets from registry...")
    local registryEntries = PresetIndex.Load()
    if not registryEntries then return totalCount end
    totalCount = totalCount + loadIndexedUserPresets(self, registryEntries)

    -- Load 'Numbered User Presets' (preset_0.json to preset_9.json)
    local numberedCount = self:_LoadNumberedUserPresets()
    totalCount = totalCount + numberedCount

    CPFPrint(0, "Preset discovery complete. Loaded %d preset(s) total.", totalCount)
    return totalCount
end

return PresetDiscovery
