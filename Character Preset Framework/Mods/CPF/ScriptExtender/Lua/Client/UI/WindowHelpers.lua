local State = Ext.Require("Client/UI/State.lua")
---@type PresetCompatibility
local PresetCompatibility = Ext.Require("Shared/Validation/PresetCompatibility.lua")

local PRESET_BUTTON_HEIGHT = 50

---@class WindowHelpers
local WindowHelpers = {}

---@return EntityHandle
local function getTargetCharacter()
    if State.TargetCharacterUUID then
        local character = Ext.Entity.Get(State.TargetCharacterUUID)
        if character then return character end
    end
    return _C()
end

---@param record PresetRecord
---@param character EntityHandle
---@return boolean
local function isRecordCompatible(record, character)
    if not PresetCompatibility or not character or not record.preset then return true end
    return #PresetCompatibility.Check(record.preset, character) == 0
end

---@param records PresetRecord[]
---@return PresetRecord[] compatible
---@return PresetRecord[] incompatible
---@return PresetRecord[] archived
function WindowHelpers.GetSortedPresets(records)
    local compatible = {}
    local incompatible = {}
    local archived = {}
    local character = getTargetCharacter()

    for _, record in ipairs(records) do
        -- The index stores archived state in the legacy `hidden` field.
        if record.indexData and record.indexData.hidden then
            table.insert(archived, record)
        elseif isRecordCompatible(record, character) then
            table.insert(compatible, record)
        else
            table.insert(incompatible, record)
        end
    end

    ---@param a PresetRecord
    ---@param b PresetRecord
    ---@return boolean
    local function sortFunc(a, b)
        local nameA = (a.preset and a.preset.Name) or ""
        local nameB = (b.preset and b.preset.Name) or ""
        return nameA < nameB
    end
    table.sort(compatible, sortFunc)
    table.sort(incompatible, sortFunc)
    table.sort(archived, sortFunc)

    return compatible, incompatible, archived
end

---@param presetsTable ExtuiTable
---@param record PresetRecord
---@param isCompatible boolean
---@return ExtuiButton
function WindowHelpers.AddPresetRow(presetsTable, record, isCompatible)
    local row = presetsTable:AddRow()
    local nameCell = row:AddCell()
    local label = (record.preset.Name .. "##" .. record.preset._id) or ("Preset " .. record.preset._id)

    local item = nameCell:AddButton(label)
    item.Size = { -1, PRESET_BUTTON_HEIGHT }
    item.UserData = {
        isCompatible = isCompatible,
        record = record,
    }
    if not isCompatible then
        item:SetColor("Button", UIColors.BUTTON_DISABLED)
        item:SetColor("Text", UIColors.TEXT_DISABLED)
    end
    item.OnClick = function()
        State:SelectPreset(record)
    end
    return item
end

---@param presetsTable ExtuiTable
---@param selected PresetRecord?
---@return ExtuiButton?
function WindowHelpers.UpdateActivePresetButton(presetsTable, selected)
    if not selected then return nil end
    local activeProfileButton = nil
    for _, child in ipairs(presetsTable.Children) do
        local row = child --[[@as ExtuiTreeParent]]
        local cell = row.Children[1] --[[@as ExtuiTreeParent]]
        local cellChild = cell.Children[1]
        if Ext.Types.IsA(cellChild, "extui::Button") then
            local button = cellChild --[[@as ExtuiButton]]
            if button.Label == selected.preset.Name .. "##" .. selected.preset._id then
                activeProfileButton = button
                button:SetColor("Button", UIColors.BUTTON_ACTIVE)
            elseif button.UserData.isCompatible then
                button:SetColor("Button", UIColors.BUTTON)
            else
                button:SetColor("Button", UIColors.BUTTON_DISABLED)
            end
        end
    end
    return activeProfileButton
end

return WindowHelpers
