---@type State
local State = Ext.Require("Client/UI/State.lua")

---@class CreateModeHelpers
local CreateModeHelpers = {}

local PREVIEW_HEIGHT = 500

---@param group ExtuiGroup
---@param labelKey string
---@param fieldName "Name"|"Author"|"Version"
---@param presetData NewPresetForm
---@return ExtuiInputText
function CreateModeHelpers.CreateInputField(group, labelKey, fieldName, presetData)
    local labelText = group:AddText(Loca.Get(labelKey))
    labelText.TextWrapPos = 0
    local input = group:AddInputText("")
    input.SameLine = true
    input.Text = presetData[fieldName]

    local data = State.NewPresetData:GetValue() --[[@as NewPresetForm]]
    input.OnChange = function()
        if fieldName == "Name" then
            data.Name = input.Text
        elseif fieldName == "Author" then
            data.Author = input.Text
        else
            data.Version = input.Text
        end
    end

    input.OnDeactivate = function()
        State.NewPresetData:OnNext(data)
    end

    return input
end

---@param group ExtuiGroup
---@param sources CopySource[]
function CreateModeHelpers.RenderCopySourceCombo(group, sources)
    local labelText = group:AddText(Loca.Get(Loca.Keys.UI_LABEL_COPY_FROM))
    labelText.TextWrapPos = 0

    ---@type string[]
    local options = {}
    for i, source in ipairs(sources) do
        options[i] = source.Name
    end

    local combo = group:AddCombo("")
    combo.SameLine = true
    combo.Options = options
    combo.SelectedIndex = State.SelectedCopySource - 1
    combo.OnChange = function()
        State:SelectCopySource(combo.SelectedIndex + 1)
    end
end

---@param group ExtuiGroup
---@param capturedData PresetData|nil
function CreateModeHelpers.RenderCompatibilityLine(group, capturedData)
    local stats = capturedData and capturedData.CCStats
    if not stats then return end

    ---@type string[]
    local values = {}
    for _, field in ipairs({
        { key = "Race", type = "Race" },
        { key = "SubRace", type = "Subrace" },
        { key = "BodyType", type = "BodyType" },
        { key = "BodyShape", type = "BodyShape" },
    }) do
        if stats[field.key] ~= nil then
            values[#values + 1] = ValueSerializer.Serialize(stats[field.key], field.type)
        end
    end
    if #values > 0 then
        local line = group:AddText(Loca.Format(Loca.Keys.UI_COMPATIBLE_WITH, table.concat(values, ", ")))
        line:SetColor("Text", UIColors.TEXT_MUTED)
        line.TextWrapPos = 0
    end
end

---@param inputGroup ExtuiGroup
---@param presetData NewPresetForm
function CreateModeHelpers.RenderInputFields(inputGroup, presetData)
    CreateModeHelpers.CreateInputField(inputGroup, Loca.Keys.UI_LABEL_NAME, "Name", presetData)
    CreateModeHelpers.CreateInputField(inputGroup, Loca.Keys.UI_LABEL_AUTHOR, "Author", presetData)
    CreateModeHelpers.CreateInputField(inputGroup, Loca.Keys.UI_LABEL_VERSION, "Version", presetData)
end

---@param group ExtuiGroup
---@return ExtuiButton btnSave
---@return ExtuiButton btnCancel
function CreateModeHelpers.RenderActionButtons(group)
    local btnSave = group:AddButton(Loca.Get(Loca.Keys.UI_BUTTON_SAVE))
    btnSave:SetColor("Button", UIColors.COLOR_GREEN)
    btnSave.OnClick = function()
        State:SaveNewPreset()
    end
    btnSave.SameLine = false

    local btnCancel = group:AddButton(Loca.Get(Loca.Keys.UI_BUTTON_CANCEL))
    btnCancel.OnClick = function()
        State:SetMode("VIEW")
    end
    btnCancel.SameLine = true

    return btnSave, btnCancel
end

---@param previewGroup ExtuiGroup
---@param capturedData PresetData|nil
function CreateModeHelpers.RenderCapturedDataPreview(previewGroup, capturedData)
    local previewChild = previewGroup:AddChildWindow("CreatePreview")
    previewChild.Size = { 0, PREVIEW_HEIGHT }

    if capturedData then
        -- Show captured data
        local capturedDataText = previewChild:AddText(Ext.Json.Stringify(capturedData))
        capturedDataText.TextWrapPos = 0
    else
        local noDataText = previewChild:AddText(Loca.Get(Loca.Keys.UI_MSG_NO_DATA_CAPTURED))
        noDataText.TextWrapPos = 0
    end
end

return CreateModeHelpers
