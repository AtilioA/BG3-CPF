---@class PresetManager
--- Service for managing user presets (Save, Edit, Archive, Unarchive, Delete)
PresetManager = {}

local USER_SOURCE = "user"

---@param preset Preset
---@return boolean success
---@return string? error
---@return string? filename
local function savePresetFileAndIndex(preset)
    local success, err, filename = PresetFileManager:SaveUserPreset(preset)
    if not success then return false, err end

    if not filename then return false, "Failed to generate filename" end

    CPFPrint(1, "Preset file saved successfully")

    -- Update the index
    success, err = PresetIndex.AddEntry(filename, preset._id, "User")
    if not success then
        CPFWarn(0, "Failed to update preset index: %s", tostring(err))
        return false, "Failed to update preset index: " .. tostring(err)
    end

    CPFPrint(1, "Preset added to index successfully")
    return true, nil, filename
end

--- Saves a user preset, registers it, and updates the index
---@param preset Preset The preset to save
---@return boolean success
---@return string? error
---@return string? filename
function PresetManager.SaveUserPreset(preset)
    CPFPrint(1, "PresetManager.SaveUserPreset called")

    if not preset or not preset._id then return false, "Invalid preset" end

    -- Use PresetFileManager to save the file
    if not PresetFileManager then return false, "PresetFileManager not loaded" end

    local success, err, filename = savePresetFileAndIndex(preset)
    if not success then return false, err end

    -- Register in memory immediately
    local regSuccess, regErr = PresetRegistry.Register(preset)
    if not regSuccess then
        CPFWarn(0, "Warning when registering user preset in registry: %s", regErr)
        return false, "Warning when registering preset in registry: " .. tostring(regErr)
    end

    -- Ensure index data is linked in registry
    PresetRegistry.UpdateIndexData(preset._id)

    CPFPrint(1, "User preset '%s' registered successfully", preset.Name)
    return true, nil, filename
end

--- Guests browse the host's catalog; even a matching local ID is not permission to edit.
---@param record PresetRecord
---@return boolean
function PresetManager.CanEditUserPreset(record)
    local entry = record and record.indexData
    return not Ext.IsServer()
        and Ext.Net.IsHost()
        and type(entry) == "table"
        and not entry.hidden
        and (not entry.modName or entry.modName == "")
        and record.preset ~= nil
        and entry.presetId == record.preset._id
        and PresetRegistry.Get(entry.presetId) == record
        and type(entry.source) == "string"
        and entry.source:lower() == USER_SOURCE
        and type(entry.filename) == "string"
        and entry.filename:match("^CPF/preset_[%w_.%-]+%.json$") ~= nil
end

-- The index can change while a confirmation is open. Neither the ID nor the file may be shared.
---@param entry PresetIndexEntry
---@return boolean
local function matchesIndex(entry)
    local found = false
    for _, current in ipairs(PresetIndex.Load() or {}) do
        if type(current) ~= "table" then return false end
        local sameFile = type(current.filename) == "string"
            and current.filename:gsub("\\", "/"):lower() == entry.filename:lower()
        if current.presetId == entry.presetId or sameFile then
            if
                found
                or current.presetId ~= entry.presetId
                or current.filename ~= entry.filename
                or current.source ~= entry.source
                or current.modName ~= entry.modName
                or current.hidden
            then
                return false
            end
            found = true
        end
    end
    return found
end

-- SaveFile can return true even on a short write.
local function saveVerified(filename, bytes)
    return Ext.IO.SaveFile(filename, bytes) and Ext.IO.LoadFile(filename, USER_SOURCE) == bytes
end

local function verifyOriginal(filename, expected)
    local previous = Ext.IO.LoadFile(filename, USER_SOURCE)
    if not previous or not expected then return nil, "Cannot verify original preset" end
    if previous ~= expected then
        -- Allow differences in JSON formatting and legacy tint normalization, not changed values.
        local ok, disk = pcall(Preset.Deserialize, previous)
        if not ok or not disk or Preset.Serialize(disk) ~= expected then
            return nil, "Preset file changed or is unreadable"
        end
    end
    return previous
end

local function writeVerified(filename, json, previous)
    -- Expected error: SaveFile or LoadFile throws on an I/O failure.
    local ok, saved = pcall(saveVerified, filename, json)
    if not ok or not saved then
        -- Expected error: LoadFile throws while inspecting a failed write.
        local loaded, actual = pcall(Ext.IO.LoadFile, filename, USER_SOURCE)
        if loaded and actual == previous then return false, "Failed to write preset" end
        -- Restore only a truncated prefix of our own write, never unrelated external changes.
        if loaded and actual and #actual < #json and json:sub(1, #actual) == actual then
            -- Expected error: a restore write may throw; report the original failure.
            local restored, verified = pcall(saveVerified, filename, previous)
            if restored and verified then return false, "Short write; restored original preset" end
        end
        return false, "Could not verify preset write", filename
    end
    return true
end

--- Update in place: never generate a new filename on rename or rewrite the index.
---@param record PresetRecord
---@param original Preset Snapshot the editor was opened against
---@param edited Preset
---@return boolean success
---@return string? error
---@return string? fileToCheck Path to inspect if neither the new nor the old contents could be verified
function PresetManager.UpdateUserPreset(record, original, edited)
    local indexData = record.indexData --[[@as PresetIndexEntry]]
    if
        not PresetManager.CanEditUserPreset(record)
        or record.preset ~= original
        or edited._id ~= original._id
        or not matchesIndex(indexData)
    then
        return false, "Preset is no longer editable"
    end

    local json, err = Preset.Serialize(edited)
    if not json then return false, err end

    local filename = indexData.filename
    local expected = Preset.Serialize(original)
    local previous, verifyErr = verifyOriginal(filename, expected)
    if not previous then return false, verifyErr end

    if json == expected then return true end

    local ok, writeErr, fileToCheck = writeVerified(filename, json, previous)
    if not ok then return false, writeErr, fileToCheck end

    record.preset = edited
    return true
end

--- Archives a user preset
---@param presetId string The ID of the preset to archive
---@return boolean success
---@return string? error
function PresetManager.ArchivePreset(presetId)
    local success, err = PresetIndex.ArchiveEntryByPresetId(presetId)
    if not success then return false, "Failed to archive preset in index: " .. tostring(err) end

    -- Update the preset's index data in the registry
    success = PresetRegistry.UpdateIndexData(presetId)
    if not success then CPFWarn(1, "Failed to update preset index data for: %s", presetId) end

    return true
end

--- Unarchives a user preset
---@param presetId string The ID of the preset to unarchive
---@return boolean success
---@return string? error
function PresetManager.UnarchivePreset(presetId)
    local success, err = PresetIndex.SetArchived(presetId, false)
    if not success then return false, "Failed to unarchive preset in index: " .. tostring(err) end

    -- Update the preset's index data in the registry
    success = PresetRegistry.UpdateIndexData(presetId)
    if not success then CPFWarn(1, "Failed to update preset index data for: %s", presetId) end

    return true
end

--- Deletes a user preset by clearing its file and removing it from the index and registry
---@param presetId string The ID of the preset to delete
---@return boolean success
---@return string? error
function PresetManager.DeletePreset(presetId)
    local entry = PresetIndex.GetEntry(presetId)
    if not entry then return false, "Preset not found in index" end

    if string.lower(entry.source or "") ~= USER_SOURCE or not entry.filename or entry.filename == "" then
        return false, "Only user preset files can be deleted"
    end

    local success, err = PresetFileManager:ClearUserPresetFile(entry.filename)
    if not success then return false, err end

    success, err = PresetIndex.DeleteEntryByPresetId(presetId)
    if not success then return false, "Failed to delete preset from index: " .. tostring(err) end

    PresetRegistry.Unregister(presetId)
    return true
end

return PresetManager
