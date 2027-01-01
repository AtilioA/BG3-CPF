---@type State
local State = Ext.Require("Client/UI/State.lua")
---@type MessageBox
local MessageBox = Ext.Require("Client/UI/Components/MessageBox.lua")
---@type PresetInspector
local PresetInspector = Ext.Require("Shared/Presets/PresetInspector.lua")
---@type PresetCompatibility
local PresetCompatibility = Ext.Require("Shared/Validation/PresetCompatibility.lua")
---@type ResourceHelper
local ResourceHelper = Ext.Require("Shared/Helpers/ResourceHelper.lua")

---@class CompatibilityInfo
---@field Warnings string[]
---@field CCChanges string? Race and body changes Character Creation will make
---@field CCError string? Why Character Creation cannot apply the preset
---@field ConfirmationKey string
---@field AllMods ModDepInfo[]
---@field MissingMods string[]

---@class ViewModeHelpers
local ViewModeHelpers = {}

-- Configuration
local UNKNOWN = "Unknown"
---@type { key: "Visuals"|"EyeColor"|"HairColor"|"SkinColor"|"Elements", locaKey: string }[]
local ATTRIBUTE_KEYS = {
    { key = "Visuals", locaKey = "UI_HEADER_VISUALS" },
    { key = "EyeColor", locaKey = "RESOURCE_EYE_COLOUR" },
    { key = "HairColor", locaKey = "RESOURCE_HAIR_COLOUR" },
    { key = "SkinColor", locaKey = "RESOURCE_SKIN_COLOR" },
    { key = "Elements", locaKey = "RESOURCE_MATERIAL_OVERRIDE" },
}

---@param button ExtuiButton
---@param enabled boolean
local function _SetEditSaveButtonEnabled(button, enabled)
    if enabled then
        button:SetColor("Button", UIColors.COLOR_GREEN)
        if StyleHelpers and StyleHelpers.EnableButton then
            StyleHelpers.EnableButton(button)
        else
            button.Disabled = false
        end
    else
        button:SetColor("Button", UIColors.BUTTON_DISABLED)
        if StyleHelpers and StyleHelpers.DisableButton then
            StyleHelpers.DisableButton(button)
        else
            button.Disabled = true
        end
    end
end

---@param editor ExtuiCollapsingHeader
---@param labelKey string
---@param text string
---@return ExtuiInputText
local function _AddLabeledInput(editor, labelKey, text)
    local labelText = editor:AddText(Loca.Get(labelKey))
    labelText.TextWrapPos = 0
    local input = editor:AddInputText("")
    input.SameLine = true
    input.Text = text
    return input
end

-- Format mod resources with filtering
---@param resources ModResource[]|nil
---@return string
local function _FormatModResources(resources)
    if not resources then return "" end

    local parts = {}
    for _, resource in ipairs(resources) do
        table.insert(parts, string.format("%s (%s)", resource.DisplayName, resource.SlotName))
    end

    return table.concat(parts, "\n\t")
end

-- Format single mod line
---@param mod ModDepInfo
---@return string|nil
local function _FormatModLine(mod)
    local resourcesText = _FormatModResources(mod.Resources)
    if resourcesText == "" then return nil end
    resourcesText = ResourceHelper:CleanDisplayName(resourcesText)

    local prefix = ""
    if not mod.IsLoaded then prefix = Loca.Get(Loca.Keys.UI_MISSING_MOD) .. " " end
    return string.format("%s%s: %s", prefix, mod.Name, resourcesText)
end

-- Collect all warnings
---@param compatibilityInfo CompatibilityInfo
---@return string[]
local function _CollectWarnings(compatibilityInfo)
    local allWarnings = {}

    for _, mod in ipairs(compatibilityInfo.AllMods) do
        if not mod.IsLoaded then
            table.insert(allWarnings, Loca.Format(Loca.Keys.UI_WARN_MISSING_MOD, mod.Name, mod.UUID))
        end
    end

    for _, warning in ipairs(compatibilityInfo.Warnings) do
        table.insert(allWarnings, warning)
    end

    return allWarnings
end

-- Show apply confirmation
---@param group ExtuiGroup
---@param record PresetRecord
---@param compatibilityInfo CompatibilityInfo
---@param keepMaterials integer[]?
local function _ShowApplyConfirmation(group, record, compatibilityInfo, keepMaterials)
    local warnings = _CollectWarnings(compatibilityInfo)
    if CCA.IsInCC() then
        if compatibilityInfo.CCError then
            State:SetStatus(Loca.Format(Loca.Keys.STATUS_FAILED_APPLY_PRESET_WITH_WARNINGS, compatibilityInfo.CCError))
            return
        end
        State:ApplyPresetInCC(record.preset, keepMaterials, compatibilityInfo.CCChanges, warnings)
        return
    end
    if #warnings == 0 then
        State:ApplyPreset(record, keepMaterials)
        return
    end

    local msg = Loca.Format(compatibilityInfo.ConfirmationKey, table.concat(warnings, "\n- "))

    MessageBox:Create(Loca.Get(Loca.Keys.UI_TITLE_COMPATIBILITY_WARNING), msg, MessageBoxMode.YesNo)
        :SetYesCallback(function()
            State:ApplyPreset(record, keepMaterials)
        end)
        :Show(group)
end

--- Show delete confirmation for an archived preset
---@param group ExtuiGroup
---@param record PresetRecord
local function _ShowDeleteConfirmation(group, record)
    MessageBox:Create(
        Loca.Get(Loca.Keys.UI_TITLE_DELETE_PRESET),
        Loca.Format(Loca.Keys.UI_MSG_DELETE_PRESET_CONFIRM, record.preset.Name),
        MessageBoxMode.YesNo
    )
        :SetYesCallback(function()
            State:DeletePreset(record)
        end)
        :Show(group)
end

-- Create active apply button
---@param group ExtuiGroup
---@param record PresetRecord
---@param boxes ExtuiCheckbox[]
---@return ExtuiButton
local function _CreateApplyButton(group, record, boxes)
    local btnApply = group:AddButton(Loca.Get(Loca.Keys.UI_BUTTON_APPLY))
    btnApply:SetColor("Button", UIColors.COLOR_GREEN)
    btnApply.OnClick = function()
        -- The panel may predate resource loading or a change of character.
        local info = ViewModeHelpers.GetCompatibilityInfo(record.preset)
        -- Snapshot plain indices before opening the dialog, never pass widgets to the network.
        ---@type integer[]?
        local selected
        for index, box in ipairs(boxes) do
            if box.Checked then
                selected = selected or {}
                table.insert(selected, index)
            end
        end
        _ShowApplyConfirmation(group, record, info, selected)
    end
    return btnApply
end

-- Render inspected value
---@param attrChild ExtuiTreeParent
---@param label string
---@param inspected table|string
local function _RenderInspectedValue(attrChild, label, inspected)
    if type(inspected) == "table" then
        if #inspected > 0 then
            local labelText = attrChild:AddText(label .. ":")
            labelText.TextWrapPos = 0
            local lines = inspected --[[@as string[] ]]
            for _, line in ipairs(lines) do
                local lineText = attrChild:AddText("  - " .. line)
                lineText.TextWrapPos = 0
            end
        end
    else
        if inspected ~= "" and not string.find(inspected, UNKNOWN) then
            local inspectedText = attrChild:AddText(string.format("%s: %s", label, inspected))
            inspectedText.TextWrapPos = 0
        end
    end
end

---@param preset Preset
---@return CompatibilityInfo
function ViewModeHelpers.GetCompatibilityInfo(preset)
    local warnings = {}
    local allMods = {}
    local missingMods = {}
    local player = _C()
    local confirmationKey = Loca.Keys.UI_MSG_COMPATIBILITY_WARNING
    ---@type string?, string?
    local ccChanges, ccError

    if PresetCompatibility and player then
        warnings = PresetCompatibility.Check(preset, player)
        if CCA.IsInCC() then
            ccError = warnings[1]
            local stats = preset.Data.CCStats
            if stats and not ccError then ccChanges = PresetCompatibility.DescribeCCChanges(stats) end
        end
        -- Missing content does not imply a race or body mismatch.
        if #warnings == 0 then confirmationKey = Loca.Keys.UI_MSG_APPLY_WITH_WARNINGS end
        for _, warning in ipairs(PresetValidator.GetMissingContentWarnings(preset.Data.CCAppearance)) do
            table.insert(warnings, warning)
        end
        allMods = Preset.GetMods(preset)
        missingMods = PresetCompatibility.CheckMods(preset)
    end

    return {
        Warnings = warnings,
        CCChanges = ccChanges,
        CCError = ccError,
        ConfirmationKey = confirmationKey,
        AllMods = allMods,
        MissingMods = missingMods,
    }
end

---@param group ExtuiGroup
---@param record PresetRecord
function ViewModeHelpers.RenderHeader(group, record)
    if not record or not record.preset then
        CPFWarn(0, "ViewModeHelpers.RenderHeader: record or record.preset is nil")
        return
    end

    local preset = record.preset
    local nameText = group:AddText(Loca.Format(Loca.Keys.UI_LABEL_NAME_VALUE, preset.Name or UNKNOWN))
    nameText.TextWrapPos = 0
    if record.indexData and record.indexData.source and string.lower(record.indexData.source) ~= "user" then
        local sourceText = group:AddText(Loca.Format(Loca.Keys.UI_LABEL_SOURCE_VALUE, record.indexData.source))
        sourceText.TextWrapPos = 0
    end
    local authorText = group:AddText(Loca.Format(Loca.Keys.UI_LABEL_AUTHOR_VALUE, preset.Author or UNKNOWN))
    authorText.TextWrapPos = 0
    local versionText = group:AddText(Loca.Format(Loca.Keys.UI_LABEL_VERSION_VALUE, preset.Version or UNKNOWN))
    versionText:SetColor("Text", UIColors.COLOR_GRAY)
    versionText.TextWrapPos = 0

    local IDText = group:AddText(Loca.Format(Loca.Keys.UI_LABEL_ID_VALUE, preset._id or UNKNOWN))
    IDText:SetColor("Text", UIColors.COLOR_GRAY)
    IDText.TextWrapPos = 0

    group:AddSeparator()
end

---@param group ExtuiGroup
---@param record PresetRecord
local function _RenderEditor(group, record)
    if not PresetManager.CanEditUserPreset(record) then return end

    local original = record.preset
    local title = Loca.Get(Loca.Keys.UI_EDIT_PRESET)
    local editor = group:AddCollapsingHeader(title .. "##" .. original._id)
    editor.DefaultOpen = false

    -- Keep these controls local: Create's asynchronous defaults must never change an edit.
    local name = _AddLabeledInput(editor, Loca.Keys.UI_LABEL_NAME, original.Name)
    local author = _AddLabeledInput(editor, Loca.Keys.UI_LABEL_AUTHOR, original.Author)
    local version = _AddLabeledInput(editor, Loca.Keys.UI_LABEL_VERSION, original.Version)
    local replace = editor:AddCheckbox(Loca.Get(Loca.Keys.UI_EDIT_REPLACE_APPEARANCE), false)

    local save = editor:AddButton(Loca.Get(Loca.Keys.UI_BUTTON_SAVE))

    local function hasChanges()
        return name.Text ~= original.Name
            or author.Text ~= original.Author
            or version.Text ~= original.Version
            or replace.Checked
    end

    local function updateSaveState()
        _SetEditSaveButtonEnabled(save, hasChanges())
    end

    local function reset()
        name.Text, author.Text, version.Text = original.Name, original.Author, original.Version
        replace.Checked = false
        updateSaveState()
    end

    name.OnChange = updateSaveState
    author.OnChange = updateSaveState
    version.OnChange = updateSaveState
    replace.OnChange = updateSaveState
    reset()

    save.OnClick = function()
        if not hasChanges() then return end
        local draft = State:PreparePresetEdit(original, name.Text, author.Text, version.Text, replace.Checked)
        if not draft then return end

        local key = Loca.Keys.UI_MSG_EDIT_PRESET_CONFIRM
        if replace.Checked then key = Loca.Keys.UI_MSG_OVERWRITE_PRESET_CONFIRM end
        MessageBox:Create(title, Loca.Format(key, original.Name), MessageBoxMode.YesNo)
            :SetYesCallback(function()
                State:SavePresetEdit(record, original, draft)
            end)
            :Show(editor)
    end

    local cancel = editor:AddButton(Loca.Get(Loca.Keys.UI_BUTTON_CANCEL))
    cancel.SameLine = true
    cancel.OnClick = function()
        reset()
        editor:SetOpen(false, "Always")
    end
end

---@param id string?
---@return string
local function materialLabel(id)
    if not id or id == Constants.NULL_UUID then return Loca.Get(Loca.Keys.VALUE_NONE) end
    local name = ResourceHelper:GetResourceDetails(id, "CharacterCreationAppearanceMaterial")
    if name == UNKNOWN or name == "" then return id end
    return name
end

---@param group ExtuiGroup
---@param preset Preset
---@param boxes ExtuiCheckbox[]
local function renderMaterialPicker(group, preset, boxes)
    local elements = preset.Data.CCAppearance.Elements
    if not elements or #elements == 0 then return end
    local section = group:AddCollapsingHeader(Loca.Get(Loca.Keys.UI_KEEP_MATERIALS) .. "##" .. preset._id)
    section.DefaultOpen = false
    local hint = section:AddText(Loca.Get(Loca.Keys.UI_KEEP_MATERIALS_HELP))
    hint.TextWrapPos = 0
    for index, row in ipairs(elements) do
        local label = string.format("#%d: %s", index, materialLabel(row.Material))
        boxes[index] = section:AddCheckbox(label, false)
    end
end

---@param group ExtuiGroup
---@param record PresetRecord
function ViewModeHelpers.RenderActions(group, record)
    ---@type ExtuiCheckbox[]
    local boxes = {}
    local btnApply = _CreateApplyButton(group, record, boxes)
    btnApply.SameLine = false

    if CCA.IsInCC() then
        local btnUndo = group:AddButton(Loca.Get(Loca.Keys.UI_BUTTON_UNDO_APPLY))
        btnUndo.SameLine = true
        btnUndo.OnClick = function()
            State:UndoApplyInCC()
        end
    end

    local buttonSpacing = group:AddSpacing()
    buttonSpacing.SameLine = true

    local isArchived = record.indexData and record.indexData.hidden

    if isArchived then
        -- Show unarchive button for archived presets
        local btnUnarchive = group:AddButton(Loca.Get(Loca.Keys.UI_BUTTON_UNARCHIVE_PRESET))
        btnUnarchive.OnClick = function()
            State:UnarchivePreset(record)
        end
        btnUnarchive.SameLine = true

        local isUserPreset = record.indexData
            and string.lower(record.indexData.source or "") == "user"
            and record.indexData.filename
            and record.indexData.filename ~= ""

        if isUserPreset then
            local btnDelete = group:AddButton(Loca.Get(Loca.Keys.UI_BUTTON_DELETE_PRESET))
            btnDelete:SetColor("Button", UIColors.COLOR_RED)
            btnDelete.OnClick = function()
                _ShowDeleteConfirmation(group, record)
            end
            btnDelete.SameLine = true
        end
    else
        -- Show Archive button for visible presets
        local btnArchive = group:AddButton(Loca.Get(Loca.Keys.UI_BUTTON_ARCHIVE_PRESET))
        btnArchive:SetColor("Button", UIColors.COLOR_RED)
        btnArchive.OnClick = function()
            State:ArchivePreset(record)
        end
        btnArchive.SameLine = true
        _RenderEditor(group, record)
    end

    renderMaterialPicker(group, record.preset, boxes)
    group:AddSeparator()
end

---@param group ExtuiGroup
---@param compatibilityInfo CompatibilityInfo
function ViewModeHelpers.RenderModList(group, compatibilityInfo)
    local allMods = compatibilityInfo.AllMods
    if #allMods == 0 then return end

    local modLines = {}
    for _, mod in ipairs(allMods) do
        local line = _FormatModLine(mod)
        if line then table.insert(modLines, line) end
    end

    if #modLines == 0 then return end

    local modsText = group:AddBulletText(Loca.Format(Loca.Keys.UI_HEADER_MODS_USED, table.concat(modLines, "\n")))
    modsText.TextWrapPos = -1

    if #compatibilityInfo.MissingMods > 0 then modsText:SetColor("Text", UIColors.COLOR_RED) end
end

---@param group ExtuiGroup
---@param compatibilityInfo CompatibilityInfo
function ViewModeHelpers.RenderWarnings(group, compatibilityInfo)
    if compatibilityInfo.CCChanges then group:AddText(compatibilityInfo.CCChanges).TextWrapPos = 0 end

    local warnings = compatibilityInfo.Warnings
    if #warnings == 0 then return end

    local compatibilityWarning =
        group:AddBulletText(Loca.Format(Loca.Keys.UI_HEADER_COMPATIBILITY_WARNINGS, table.concat(warnings, "\n")))
    compatibilityWarning:SetColor("Text", UIColors.COLOR_ORANGE)
    compatibilityWarning.TextWrapPos = -1
end

---@param group ExtuiGroup
---@param preset Preset
function ViewModeHelpers.RenderAttributes(group, preset)
    local attrChild = group:AddChildWindow("AttributesView")
    local appearanceData = preset.Data and preset.Data.CCAppearance

    if not appearanceData then
        local noDataText = attrChild:AddText(Loca.Get(Loca.Keys.UI_MSG_NO_DATA_AVAILABLE))
        noDataText.TextWrapPos = 0
        return
    end

    local appearanceTable = appearanceData --[[@as table<string, any>]]
    for _, config in ipairs(ATTRIBUTE_KEYS) do
        local value = appearanceTable[config.key]
        if value then
            local inspected = PresetInspector:Inspect(config.key, value)
            if inspected then
                local label = Loca.Get(Loca.Keys[config.locaKey])
                if label == "[NO LOCA " .. tostring(Loca.Keys[config.locaKey]) .. "]" then label = config.key end
                _RenderInspectedValue(attrChild, label, inspected)
            end
        end
    end
end

return ViewModeHelpers
