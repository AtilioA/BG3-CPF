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
---@field ConfirmationKey string
---@field AllMods ModDepInfo[]
---@field MissingMods string[]

---@class ViewModeHelpers
local ViewModeHelpers = {}

-- Configuration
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
local function _ShowApplyConfirmation(group, record, compatibilityInfo)
    local warnings = _CollectWarnings(compatibilityInfo)
    if #warnings == 0 then
        State:ApplyPreset(record)
        return
    end

    local msg = Loca.Format(compatibilityInfo.ConfirmationKey, table.concat(warnings, "\n- "))

    MessageBox:Create(Loca.Get(Loca.Keys.UI_TITLE_COMPATIBILITY_WARNING), msg, MessageBoxMode.YesNo)
        :SetYesCallback(function()
            State:ApplyPreset(record)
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

-- Create disabled apply button for CC
---@param group ExtuiGroup
---@return ExtuiButton
local function _CreateDisabledApplyButton(group)
    local ccWarning = group:AddText(Loca.Get(Loca.Keys.UI_WARN_CC_RESTRICTION))
    ccWarning:SetColor("Text", UIColors.COLOR_RED)
    ccWarning.TextWrapPos = 0

    local btnApply = group:AddButton(Loca.Get(Loca.Keys.UI_BUTTON_CANNOT_APPLY))
    if StyleHelpers and StyleHelpers.DisableButton then
        StyleHelpers.DisableButton(btnApply)
    else
        btnApply.Disabled = true
    end

    return btnApply
end

-- Create active apply button
---@param group ExtuiGroup
---@param record PresetRecord
---@param compatibilityInfo CompatibilityInfo
---@return ExtuiButton
local function _CreateApplyButton(group, record, compatibilityInfo)
    local btnApply = group:AddButton(Loca.Get(Loca.Keys.UI_BUTTON_APPLY))
    btnApply:SetColor("Button", UIColors.COLOR_GREEN)
    btnApply.OnClick = function()
        _ShowApplyConfirmation(group, record, compatibilityInfo)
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
        if inspected ~= "" and not string.find(inspected, "Unknown") then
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

    if PresetCompatibility and player then
        warnings = PresetCompatibility.Check(preset, player)
        local visualWarning = PresetValidator.GetVisualWarning(preset)
        if visualWarning then
            -- An unresolved resource does not imply a race or body mismatch.
            if #warnings == 0 then confirmationKey = Loca.Keys.UI_MSG_APPLY_WITH_VISUAL_WARNING end
            table.insert(warnings, visualWarning)
        end
        allMods = Preset.GetMods(preset)
        missingMods = PresetCompatibility.CheckMods(preset)
    end

    return {
        Warnings = warnings,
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
    local nameText = group:AddText(Loca.Format(Loca.Keys.UI_LABEL_NAME_VALUE, preset.Name or "Unknown"))
    nameText.TextWrapPos = 0
    if record.indexData and record.indexData.source and string.lower(record.indexData.source) ~= "user" then
        local sourceText = group:AddText(Loca.Format(Loca.Keys.UI_LABEL_SOURCE_VALUE, record.indexData.source))
        sourceText.TextWrapPos = 0
    end
    local authorText = group:AddText(Loca.Format(Loca.Keys.UI_LABEL_AUTHOR_VALUE, preset.Author or "Unknown"))
    authorText.TextWrapPos = 0
    local versionText = group:AddText(Loca.Format(Loca.Keys.UI_LABEL_VERSION_VALUE, preset.Version or "Unknown"))
    versionText:SetColor("Text", UIColors.COLOR_GRAY)
    versionText.TextWrapPos = 0

    local IDText = group:AddText(Loca.Format(Loca.Keys.UI_LABEL_ID_VALUE, preset._id or "Unknown"))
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

---@param group ExtuiGroup
---@param record PresetRecord
---@param compatibilityInfo CompatibilityInfo
function ViewModeHelpers.RenderActions(group, record, compatibilityInfo)
    -- Disable button in CC
    local isInCC = CCA.IsInCC() and not Ext.Debug.IsDeveloperMode()
    ---@type ExtuiButton
    local btnApply
    if isInCC then
        btnApply = _CreateDisabledApplyButton(group)
    else
        btnApply = _CreateApplyButton(group, record, compatibilityInfo)
    end

    btnApply.SameLine = false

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
