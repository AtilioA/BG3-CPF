---@type State
local State = Ext.Require("Client/UI/State.lua")
local RenderHelper = Ext.Require("Client/UI/RenderHelper.lua")
---@type ViewModeHelpers
local ViewModeHelpers = Ext.Require("Client/UI/Modes/ViewModeHelpers.lua")
---@type PresetCompatibility
local PresetCompatibility = Ext.Require("Shared/Validation/PresetCompatibility.lua")

local ViewMode = {}

---@param preset Preset|nil
---@param player EntityHandle|nil
---@return boolean
local function hasCompatibilityWarnings(preset, player)
    if not player or not preset then return false end
    return #PresetCompatibility.Check(preset, player) > 0
end

---@param presets PresetRecord[]
---@param player EntityHandle|nil
---@return integer archivedCount
---@return integer visibleCount
---@return integer compatibleVisibleCount
---@return boolean anyArchivedWouldBeIncompatible
local function tallyPresets(presets, player)
    local archivedCount = 0
    local visibleCount = 0
    local compatibleVisibleCount = 0
    local anyArchivedWouldBeIncompatible = false

    for _, record in ipairs(presets) do
        local isArchived = record.indexData and record.indexData.hidden

        if isArchived then
            archivedCount = archivedCount + 1

            -- Check if this archived preset would be incompatible if unarchived
            if hasCompatibilityWarnings(record.preset, player) then anyArchivedWouldBeIncompatible = true end
        else
            visibleCount = visibleCount + 1

            -- Check if this visible preset is compatible
            -- If we can't check compatibility, assume compatible
            if not hasCompatibilityWarnings(record.preset, player) then
                compatibleVisibleCount = compatibleVisibleCount + 1
            end
        end
    end

    return archivedCount, visibleCount, compatibleVisibleCount, anyArchivedWouldBeIncompatible
end

--- Analyzes all presets and determines which empty-state message to show
--- Returns a localization key based on preset state
---@return string locaKey The localization key for the appropriate message
function ViewMode:GetEmptyMessageKey()
    local storedPresets = State.Presets:GetValue() --[[@as PresetRecord[]|nil]]
    local presets = storedPresets or {}
    local totalCount = #presets

    -- No presets at all
    if totalCount == 0 then return Loca.Keys.UI_MSG_NO_PRESETS end

    local player = _C()
    local archivedCount, visibleCount, compatibleVisibleCount, anyArchivedWouldBeIncompatible =
        tallyPresets(presets, player)

    -- All presets are archived
    if archivedCount == totalCount then
        if anyArchivedWouldBeIncompatible then
            return Loca.Keys.UI_MSG_ALL_ARCHIVED_AND_INCOMPATIBLE
        else
            return Loca.Keys.UI_MSG_ALL_PRESETS_ARCHIVED
        end
    end

    -- All visible presets are incompatible
    if visibleCount > 0 and compatibleVisibleCount == 0 then return Loca.Keys.UI_MSG_ALL_PRESETS_INCOMPATIBLE end

    -- Default: normal selection prompt
    return Loca.Keys.UI_MSG_SELECT_PRESET
end

function ViewMode:Render(parent)
    -- Create reactive group that re-renders when SelectedPreset changes
    RenderHelper.CreateReactiveGroup(
        parent,
        "ViewModeContent",
        State.SelectedPreset,
        ---@param group ExtuiGroup
        ---@param record PresetRecord|nil
        function(group, record)
            if not record or not record.preset then
                local messageKey = ViewMode:GetEmptyMessageKey()
                local messageText = group:AddText(Loca.Get(messageKey))
                messageText.TextWrapPos = 0
                return
            end

            local preset = record.preset

            -- Header
            ViewModeHelpers.RenderHeader(group, record)

            -- Compatibility checks
            local compatibilityInfo = ViewModeHelpers.GetCompatibilityInfo(preset)

            -- Actions
            ViewModeHelpers.RenderActions(group, record, compatibilityInfo)

            -- Display all mods used by the preset
            ViewModeHelpers.RenderModList(group, compatibilityInfo)

            -- Warnings
            ViewModeHelpers.RenderWarnings(group, compatibilityInfo)

            -- Attributes (read-only)
            ViewModeHelpers.RenderAttributes(group, preset)
        end
    )
end

return ViewMode
