---@type RX
local rx = Ext.Require("Lib/reactivex/_init.lua")

local STATUS_MESSAGE_TIMEOUT = 3000
local MILLISECONDS_PER_SECOND = 1000
local STATUS_CHARS_PER_SECOND = 20
local CHARACTER_CHANGE_DELAY_TICKS = 15
local VIEW_MODE = "VIEW"
local CREATE_MODE = "CREATE"
local IMPORT_MODE = "IMPORT"

---@class NewPresetForm
---@field Name string
---@field Author string
---@field Version string

---@class CopySource
---@field Name string Combo label and default preset name
---@field Data PresetData? Nil for the controlled character, which is captured live

---@class State
---@field ViewMode BehaviorSubject
---@field SelectedPreset BehaviorSubject
---@field Presets BehaviorSubject
---@field StatusMessage BehaviorSubject
---@field CapturedData BehaviorSubject
---@field TargetCharacterUUID string|nil
---@field CopySources BehaviorSubject
---@field SelectedCopySource integer
---@field NewPresetData BehaviorSubject
---@field ImportBuffer BehaviorSubject
---@field _statusSubscription any
---@field _statusTimerHandle any
local State = {
    ViewMode = rx.BehaviorSubject.Create(VIEW_MODE),
    SelectedPreset = rx.BehaviorSubject.Create(nil),
    Presets = rx.BehaviorSubject.Create({}),
    StatusMessage = rx.BehaviorSubject.Create(""),
    CapturedData = rx.BehaviorSubject.Create(nil),
    TargetCharacterUUID = nil,
    CopySources = rx.BehaviorSubject.Create({}),
    SelectedCopySource = 1,

    -- Buffers
    NewPresetData = rx.BehaviorSubject.Create({
        Name = "",
        Author = "",
        Version = "1.0",
    }),
    ImportBuffer = rx.BehaviorSubject.Create(""),

    _statusSubscription = nil,
}

---@param msg string
---@return number
function State:GetStatusMessageDuration(msg)
    local increase = #msg / STATUS_CHARS_PER_SECOND * MILLISECONDS_PER_SECOND
    return STATUS_MESSAGE_TIMEOUT + increase
end

-- Helper to set status
---@param msg string
function State:SetStatus(msg)
    self.StatusMessage:OnNext(msg)

    -- Auto-clear logic to avoid clearing new messages
    if self._statusTimerHandle then
        Ext.Timer.Cancel(self._statusTimerHandle)
        self._statusTimerHandle = nil
    end

    if msg ~= "" then
        -- Clear after STATUS_MESSAGE_TIMEOUT using Ext.Timer
        self._statusTimerHandle = Ext.Timer.WaitFor(self:GetStatusMessageDuration(msg), function()
            self._statusTimerHandle = nil
            if self.StatusMessage:GetValue() == msg then self.StatusMessage:OnNext("") end
        end)
    end
end

-- REFACTOR: make this less brittle for changes to modes
---@param mode string
function State:SetMode(mode)
    -- NOTE: there's a small bug causing view mode being set twice and cascading repeated logic
    -- Validate mode
    if not (mode == VIEW_MODE or mode == CREATE_MODE or mode == IMPORT_MODE) then return end

    if self.ViewMode:GetValue() == mode then return end

    self.ViewMode:OnNext(mode)
    -- Mode switch currently resets no buffers.
end

function State:OnCharacterChanged(entity)
    if not entity or not entity.Uuid then return end

    -- Avoid issues when switching characters back and forth
    VCTimer:OnTicks(CHARACTER_CHANGE_DELAY_TICKS, function()
        self.TargetCharacterUUID = entity.Uuid.EntityUuid

        self:ResetCopySources()
        self:UpdateCapturedData()
        self:UpdateFormDefaults()
        self:UpdatePresetCompatibility()
        self:RefreshUI()
    end)
end

function State:RefreshPresets()
    -- Get presets from registry
    local recordsArray = PresetRegistry.GetAllAsArray()

    -- Pass all records to the UI (including archived ones)
    -- WindowHelpers will handle filtering them into categories
    self.Presets:OnNext(recordsArray)

    -- Count only visible presets for status message
    local visibleCount = 0
    for _, record in ipairs(recordsArray) do
        if not (record.indexData and record.indexData.hidden) then visibleCount = visibleCount + 1 end
    end

    self:SetStatus(
        Loca.FormatPlural(Loca.Keys.STATUS_FOUND_PRESETS_SINGULAR, Loca.Keys.STATUS_FOUND_PRESETS_PLURAL, visibleCount)
    )
    CPFPrint(1, "Refreshed UI with %d preset(s)", visibleCount)

    -- Also update compatibility when refreshing presets
    self:UpdatePresetCompatibility()
end

---@param record PresetRecord|nil
function State:SelectPreset(record)
    self.SelectedPreset:OnNext(record)
    if record and record.preset then
        self:SetStatus(Loca.Format(Loca.Keys.STATUS_SELECTED_PRESET, record.preset.Name))
    end
    self:SetMode(VIEW_MODE)
end

---@return PresetData|nil
function State:UpdateCapturedData()
    if not self.TargetCharacterUUID then self.TargetCharacterUUID = _C().Uuid.EntityUuid end

    ---@type PresetData|nil
    local data = nil
    if self.TargetCharacterUUID then
        local character = Ext.Entity.Get(self.TargetCharacterUUID)
        if character then
            data = Preset.ExtractData(character, true)
            self.CapturedData:OnNext(data)
        end
    end

    -- Fallback to existing captured data if re-capture failed
    if not data then
        data = self.CapturedData:GetValue() --[[@as PresetData|nil]]
    end

    return data
end

--- Selects the controlled character, then adds the player's Dream Guardians when the server replies
function State:ResetCopySources()
    local character = _C()
    ---@type CopySource
    local characterSource = { Name = "" }
    if character and character.DisplayName then
        characterSource.Name = Ext.Loca.GetTranslatedString(character.DisplayName.NameKey.Handle.Handle)
    end

    self.SelectedCopySource = 1
    self.CopySources:OnNext({ characterSource })

    NetChannels.RequestDreamGuardians:RequestToServer({}, function(response)
        ---@cast response { Guardians: DreamGuardianData[] }
        ---@type CopySource[]
        local sources = { characterSource }
        for _, guardian in ipairs(response.Guardians) do
            table.insert(sources, {
                Name = Loca.Format(
                    Loca.Keys.UI_SOURCE_DREAM_GUARDIAN,
                    guardian.AvatarName,
                    Loca.Get(Loca.Keys.VANILLA_DREAM_GUARDIAN)
                ),
                Data = guardian.Data,
            })
        end
        self.CopySources:OnNext(sources)
    end)
end

---@param index integer
function State:SelectCopySource(index)
    self.SelectedCopySource = index

    local sources = self.CopySources:GetValue() --[[@as CopySource[] ]]
    local source = sources[index]
    if source.Data then
        self.CapturedData:OnNext(source.Data)
    else
        self:UpdateCapturedData()
    end

    local presetData = self.NewPresetData:GetValue() --[[@as NewPresetForm]]
    presetData.Name = source.Name
    self.NewPresetData:OnNext(presetData)
end

function State:UpdateFormDefaults()
    -- Get the client player entity
    RequestUserInfo({
        OnSuccess = function(response)
            local data = self.NewPresetData:GetValue() --[[@as NewPresetForm]]
            if response.UserName and response.UserName ~= "" then data.Author = response.UserName end
            local entity = _C()
            if entity then data.Name = Ext.Loca.GetTranslatedString(entity.DisplayName.NameKey.Handle.Handle) end

            -- Trigger reactive update
            self.NewPresetData:OnNext(data)
            CPFPrint(1, "Populated preset defaults: Author=%s, Name=%s", data.Author, data.Name)
        end,
        OnFailure = function(response)
            CPFWarn(1, "Failed to retrieve user info from server")
        end,
    })
end

function State:UpdatePresetCompatibility()
    -- Trigger UI refresh by re-emitting presets
    -- This ensures that the preset list in Window.lua re-renders and re-evaluates compatibility
    self.Presets:OnNext(self.Presets:GetValue() --[[@as PresetRecord[] ]])
end

function State:RefreshUI()
    local currentMode = self.ViewMode:GetValue() --[[@as string]]
    self.ViewMode:OnNext(currentMode)
end

function State:CaptureCharacterData()
    local function captureData(player)
        if not player then
            CPFWarn(0, "Could not find player entity")
            self:SetStatus(Loca.Get(Loca.Keys.STATUS_ERROR_PLAYER_NOT_FOUND))
            return
        end

        -- Store the target UUID for later use (saving)
        if player.Uuid then self.TargetCharacterUUID = player.Uuid.EntityUuid end

        -- Get the unified data (Stats + Appearance)
        local unifiedData = Preset.ExtractData(player, true)

        if not unifiedData or not unifiedData.CCAppearance then
            CPFWarn(0, "Player entity does not have CharacterCreationAppearance component")
            self:SetStatus(Loca.Get(Loca.Keys.STATUS_ERROR_CAPTURE_FAILED))
            return
        end

        self.CapturedData:OnNext(unifiedData)

        -- Get character name for display
        local displayName = ""
        if player.DisplayName and player.DisplayName.NameKey then
            displayName = Ext.Loca.GetTranslatedString(player.DisplayName.NameKey.Handle.Handle)
        end

        self:SetMode(CREATE_MODE)
        self:SetStatus(Loca.Format(Loca.Keys.STATUS_CAPTURED_DATA, displayName))
        CPFPrint(1, "Successfully captured CCA data from player")
    end

    -- Get the client player entity
    RequestUserInfo({
        OnSuccess = function(response)
            local character = _C()
            local data = self.NewPresetData:GetValue() --[[@as NewPresetForm]]
            if response.UserName and response.UserName ~= "" then data.Author = response.UserName end
            if character and character.DisplayName then
                data.Name = Ext.Loca.GetTranslatedString(character.DisplayName.NameKey.Handle.Handle)
            end

            self:ResetCopySources()
            captureData(character)
            -- Trigger reactive update
            self.NewPresetData:OnNext(data)
            CPFPrint(1, "Populated preset defaults: Author=%s, Name=%s", data.Author, data.Name)
        end,
        OnFailure = function(response)
            CPFWarn(1, "Failed to retrieve user info from server")
        end,
    })
end

function State:SaveNewPreset()
    local sources = self.CopySources:GetValue() --[[@as CopySource[] ]]
    local source = sources[self.SelectedCopySource]
    -- Re-capture the character on save to ensure its data is up-to-date
    local data = source.Data or self:UpdateCapturedData()

    if not data then
        self:SetStatus(Loca.Get(Loca.Keys.STATUS_ERROR_NO_DATA_TO_SAVE))
        return
    end

    local presetData = self.NewPresetData:GetValue() --[[@as NewPresetForm]]
    local name = presetData.Name
    if name == "" then
        self:SetStatus(Loca.Get(Loca.Keys.STATUS_ERROR_NAME_REQUIRED))
        return
    end

    -- Use global Preset module
    if not Preset.Create then
        CPFWarn(0, "Preset module not loaded")
        self:SetStatus(Loca.Get(Loca.Keys.STATUS_ERROR_PRESET_MODULE_NOT_LOADED))
        return
    end

    local newPreset = Preset.Create(name, presetData.Author, presetData.Version, data)
    if not newPreset then
        CPFWarn(0, "Failed to create preset object")
        self:SetStatus(Loca.Get(Loca.Keys.STATUS_ERROR_CREATING_PRESET))
        return
    end

    -- Get target entity for portrait generation; a guardian preset must not get the character's portrait
    local targetEntity = nil
    if self.TargetCharacterUUID and not source.Data then targetEntity = Ext.Entity.Get(self.TargetCharacterUUID) end

    -- Use Preset module to orchestrate the complete save workflow
    if not Preset.SaveUserPreset then
        CPFWarn(0, "Preset.SaveUserPreset not available")
        self:SetStatus(Loca.Get(Loca.Keys.STATUS_ERROR_PRESET_MODULE_NOT_LOADED))
        return
    end

    local success, err = Preset.SaveUserPreset(newPreset, targetEntity)
    if not success then
        CPFWarn(1, "Failed to save preset: %s", tostring(err))
        self:SetStatus(Loca.Format(Loca.Keys.STATUS_ERROR_REGISTER_PRESET, tostring(err)))
        return
    end

    self:SetStatus(Loca.Format(Loca.Keys.STATUS_PRESET_SAVED, name))
    self:RefreshPresets()

    -- Select the new preset (need to fetch the record)
    local record = PresetRegistry.Get(newPreset._id)
    if record then self:SelectPreset(record) end
end

-- Never fall back to a cached character or Dream Guardian when overwriting an existing file.
---@param draft Preset
---@return Preset|nil
local function captureForEdit(draft)
    local player = _C()
    local data = player and Preset.ExtractData(player, true)
    if not data then return nil end
    local stats = data.CCStats
    local visuals = data.CCAppearance and data.CCAppearance.Visuals
    if
        not stats
        or not UuidValidator.IsValidUuid(stats.Race)
        or stats.Race == Constants.NULL_UUID
        or stats.BodyShape == nil
        or stats.BodyType == nil
        or not visuals
        or #visuals == 0
    then
        return nil
    end
    return Preset.Create(draft.Name, draft.Author, draft.Version, data)
end

--- Freeze the edits before confirmation. The original record stays untouched until the write succeeds.
---@param original Preset
---@param name string
---@param author string
---@param version string
---@param replaceAppearance boolean
---@return Preset|nil
function State:PreparePresetEdit(original, name, author, version, replaceAppearance)
    if not name:find("%S") or not version:find("%S") then
        self:SetStatus(Loca.Get(Loca.Keys.STATUS_EDIT_FIELDS_REQUIRED))
        return
    end

    local draft = Table.deepcopy(original) --[[@as Preset]]
    draft.Name, draft.Author, draft.Version = name, author, version
    if replaceAppearance then
        -- Expected error: capture fails when appearance data is incomplete.
        local ok, capture = pcall(captureForEdit, draft)
        if not ok or not capture then
            self:SetStatus(Loca.Get(Loca.Keys.STATUS_ERROR_CAPTURE_FAILED))
            return
        end
        draft.Data.CCAppearance = capture.Data.CCAppearance
        draft.Data.CCStats = capture.Data.CCStats
        draft.Dependencies = capture.Dependencies
        draft.SchemaVersion = capture.SchemaVersion
    end
    return draft
end

---@param record PresetRecord
---@param original Preset
---@param draft Preset
function State:SavePresetEdit(record, original, draft)
    local viewMode = self.ViewMode:GetValue() --[[@as string]]
    if viewMode ~= VIEW_MODE or self.SelectedPreset:GetValue() ~= record then return end
    -- Expected error: PresetManager.UpdateUserPreset can throw on I/O errors.
    local ok, saved, err, fileToCheck = pcall(PresetManager.UpdateUserPreset, record, original, draft)
    if not ok or not saved then
        ---@type boolean|string|nil
        local reason = saved
        if ok then reason = err end
        CPFWarn(0, "Failed to update preset: %s", tostring(reason))
        local status = Loca.Get(Loca.Keys.STATUS_ERROR_EDIT_PRESET)
        if fileToCheck then status = Loca.Format(Loca.Keys.STATUS_EDIT_CHECK_FILE, fileToCheck) end
        self:SetStatus(status)
        return
    end

    self:RefreshPresets()
    self:SelectPreset(record)
    self:SetStatus(Loca.Format(Loca.Keys.STATUS_PRESET_SAVED, draft.Name))
end

--- Mark a preset as archived
---@param record PresetRecord
function State:ArchivePreset(record)
    if not record or not record.preset then return end

    if not PresetManager.ArchivePreset then
        CPFWarn(0, "PresetManager not available")
        self:SetStatus(Loca.Get(Loca.Keys.STATUS_ERROR_DISCOVERY_NOT_AVAILABLE))
        return
    end

    local success, err = PresetManager.ArchivePreset(record.preset._id)
    if not success then
        CPFWarn(0, "Failed to archive preset: %s", tostring(err))
        self:SetStatus(Loca.Format(Loca.Keys.STATUS_ERROR_ARCHIVE_PRESET, tostring(err)))
        return
    end

    self:SetStatus(Loca.Format(Loca.Keys.STATUS_PRESET_ARCHIVED, record.preset.Name))
    self:RefreshPresets()
    self.SelectedPreset:OnNext(nil)
end

--- Mark a preset as unarchived
---@param record PresetRecord
function State:UnarchivePreset(record)
    if not record or not record.preset then return end

    if not PresetManager.UnarchivePreset then
        CPFWarn(0, "PresetManager not available")
        self:SetStatus(Loca.Get(Loca.Keys.STATUS_ERROR_DISCOVERY_NOT_AVAILABLE))
        return
    end

    local success, err = PresetManager.UnarchivePreset(record.preset._id)
    if not success then
        CPFWarn(0, "Failed to unarchive preset: %s", tostring(err))
        self:SetStatus(Loca.Format(Loca.Keys.STATUS_ERROR_UNARCHIVE_PRESET, tostring(err)))
        return
    end
    self:SetStatus(Loca.Format(Loca.Keys.STATUS_PRESET_UNARCHIVED, record.preset.Name))
    self:RefreshPresets()
    -- Keep the preset selected after unarchiving
    -- We need to get the updated record from the registry
    local updatedRecord = PresetRegistry.Get(record.preset._id)
    if updatedRecord then self.SelectedPreset:OnNext(updatedRecord) end
end

--- Delete an archived user preset from the index and clear its file
---@param record PresetRecord
function State:DeletePreset(record)
    if not record or not record.preset then return end

    if not PresetManager.DeletePreset then
        CPFWarn(0, "PresetManager not available")
        self:SetStatus(Loca.Get(Loca.Keys.STATUS_ERROR_DISCOVERY_NOT_AVAILABLE))
        return
    end

    local success, err = PresetManager.DeletePreset(record.preset._id)
    if not success then
        CPFWarn(0, "Failed to delete preset: %s", tostring(err))
        self:SetStatus(Loca.Format(Loca.Keys.STATUS_ERROR_DELETE_PRESET, tostring(err)))
        return
    end

    self:SetStatus(Loca.Format(Loca.Keys.STATUS_PRESET_DELETED, record.preset.Name))
    self:RefreshPresets()
    self.SelectedPreset:OnNext(nil)
end

---@param result CCApplyResult
---@param preset Preset?
function State:_ReportCCResult(result, preset)
    MCM.OpenMCMWindow()
    -- The page lists the race and body changes that were just made.
    self.SelectedPreset:OnNext(self.SelectedPreset:GetValue())
    if not result.Success then
        self:SetStatus(Loca.Format(Loca.Keys.STATUS_FAILED_APPLY_PRESET_WITH_WARNINGS, result.Error))
        return
    end
    ---@type string?
    local notApplied
    if #result.NotApplied > 0 then
        notApplied = Loca.Format(Loca.Keys.CC_WARN_NOT_APPLIED, table.concat(result.NotApplied, ", "))
    end
    if not preset then
        local status = Loca.Get(Loca.Keys.STATUS_CC_UNDONE)
        if notApplied then status = status .. " " .. notApplied end
        self:SetStatus(status)
        return
    end

    local warnings = PresetValidator.GetMissingContentWarnings(preset.Data.CCAppearance)
    if notApplied then table.insert(warnings, notApplied) end
    if #warnings == 0 then
        self:SetStatus(Loca.Format(Loca.Keys.STATUS_APPLIED_PRESET, preset.Name))
    else
        self:SetStatus(
            Loca.Format(Loca.Keys.STATUS_APPLIED_PRESET_WITH_WARNINGS, preset.Name, table.concat(warnings, "; "))
        )
    end
end

--- Apply a preset in Character Creation, after one confirmation if there is anything to confirm.
---@param preset Preset
---@param keepMaterials integer[]?
---@param changes string? Race and body changes to confirm
---@param warnings string[] Anything else to confirm
function State:ApplyPresetInCC(preset, keepMaterials, changes, warnings)
    local function apply()
        CCPresetApplier.Apply(preset.Data, keepMaterials, function(result)
            self:_ReportCCResult(result, preset)
        end)
    end

    -- The window would cover the message box and the character.
    MCM.CloseMCMWindow()
    ---@param confirmed boolean
    local function onAnswer(confirmed)
        if confirmed then
            apply()
        else
            MCM.OpenMCMWindow()
        end
    end
    if #warnings > 0 then
        if changes then table.insert(warnings, 1, changes) end
        RequestCCConfirmation(
            Loca.Format(Loca.Keys.UI_MSG_APPLY_WITH_WARNINGS, table.concat(warnings, "\n- ")),
            onAnswer
        )
    elseif changes then
        CCChangePrompt.Ask(preset.Name, changes, onAnswer)
    else
        apply()
    end
end

function State:UndoApplyInCC()
    -- Close first: a refused undo reports at once and opens the window again.
    MCM.CloseMCMWindow()
    local started = CCPresetApplier.Undo(function(result)
        self:_ReportCCResult(result)
    end)
    if not started then
        MCM.OpenMCMWindow()
        self:SetStatus(Loca.Get(Loca.Keys.STATUS_CC_NOTHING_TO_UNDO))
    end
end

---@param record PresetRecord
---@param keepMaterials? integer[]
function State:ApplyPreset(record, keepMaterials)
    if not record or not record.preset then return end
    local preset = record.preset

    -- Get the client player entity
    local player = _C()

    if not player then
        CPFWarn(0, "Could not find player entity")
        self:SetStatus(Loca.Get(Loca.Keys.STATUS_ERROR_PLAYER_NOT_FOUND))
        return
    end

    -- Get the player's UUID
    local playerUuid = player.Uuid.EntityUuid
    if not playerUuid then
        CPFWarn(0, "Could not get player UUID")
        self:SetStatus(Loca.Get(Loca.Keys.STATUS_ERROR_PLAYER_UUID_NOT_FOUND))
        return
    end

    -- Send request to server to apply preset
    RequestApplyPreset(playerUuid, preset, {
        KeepMaterials = keepMaterials,
        OnSuccess = function(response)
            if response.Warnings and #response.Warnings > 0 then
                self:SetStatus(
                    Loca.Format(
                        Loca.Keys.STATUS_APPLIED_PRESET_WITH_WARNINGS,
                        preset.Name,
                        table.concat(response.Warnings, "; ")
                    )
                )
            else
                self:SetStatus(Loca.Format(Loca.Keys.STATUS_APPLIED_PRESET, preset.Name))
            end
            CPFPrint(1, "Successfully applied preset: %s", preset.Name)
        end,
        OnFailure = function(warnings, response)
            if warnings and #warnings > 0 then
                self:SetStatus(
                    Loca.Format(Loca.Keys.STATUS_FAILED_APPLY_PRESET_WITH_WARNINGS, table.concat(warnings, "; "))
                )
            else
                self:SetStatus(Loca.Get(Loca.Keys.STATUS_FAILED_APPLY_PRESET))
            end
            CPFWarn(0, "Failed to apply preset: %s", preset.Name)
        end,
    })
end

---@param buffer string
---@return Preset|nil preset
---@return string? errorMessage
local function deserializeImportedPreset(buffer)
    -- Expected error: Preset.Deserialize can throw on malformed input.
    local success, presetOrError, presetDeserializeError = xpcall(function()
        return Preset.Deserialize(buffer)
    end, function(err)
        return debug.traceback(tostring(err), 2)
    end)

    if not success then
        local trace = tostring(presetOrError)
        CPFWarn(0, "Import failed: %s", trace)
        return nil, trace
    end

    -- Handle xpcall result (first return is success boolean)
    if not presetOrError then
        local errorMessage = Preset.GetErrorMessage(presetDeserializeError)
        CPFWarn(0, "Failed to parse/validate import buffer: %s", errorMessage)
        return nil, errorMessage
    end

    return presetOrError, nil
end

function State:ImportFromBuffer()
    local buffer = self.ImportBuffer:GetValue() --[[@as string]]
    if buffer == "" then
        self:SetStatus(Loca.Get(Loca.Keys.STATUS_ERROR_IMPORT_EMPTY))
        return
    end

    if not Preset.Deserialize then
        CPFWarn(0, "Preset module not loaded")
        self:SetStatus(Loca.Get(Loca.Keys.STATUS_ERROR_PRESET_MODULE_NOT_LOADED))
        return
    end

    local actualPreset, errorMessage = deserializeImportedPreset(buffer)
    if not actualPreset then
        self:SetStatus(Loca.Format(Loca.Keys.STATUS_IMPORT_ERROR, errorMessage or ""))
        return
    end

    -- Use PresetManager to register (handles both registry and index)
    if not PresetManager.SaveUserPreset then
        CPFWarn(0, "PresetManager not available")
        self:SetStatus(Loca.Get(Loca.Keys.STATUS_ERROR_DISCOVERY_NOT_AVAILABLE))
        return
    end

    local registrationSuccess, err = PresetManager.SaveUserPreset(actualPreset)
    if not registrationSuccess then
        CPFWarn(0, "Failed to register imported preset: %s", tostring(err))
        self:SetStatus(Loca.Format(Loca.Keys.STATUS_IMPORT_ERROR, tostring(err)))
        return
    end

    -- Unarchive preset just in case
    PresetIndex.SetArchived(actualPreset._id, false)
    self.ImportBuffer:OnNext("")
    self:SetStatus(Loca.Format(Loca.Keys.STATUS_IMPORTED_PRESET, actualPreset.Name))
    self:RefreshPresets()

    local record = PresetRegistry.Get(actualPreset._id)
    if record then self:SelectPreset(record) end
end

return State
