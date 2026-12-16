local State = Ext.Require("Client/UI/State.lua")
local RenderHelper = Ext.Require("Client/UI/RenderHelper.lua")
---@type WindowHelpers
local WindowHelpers = Ext.Require("Client/UI/WindowHelpers.lua")

-- Mode Registry
local Modes = {
    VIEW = Ext.Require("Client/UI/Modes/ViewMode.lua"),
    CREATE = Ext.Require("Client/UI/Modes/CreateMode.lua"),
    IMPORT = Ext.Require("Client/UI/Modes/ImportMode.lua"),
}

local DEBUG_TOOLBAR_LEVEL = 3
local INCOMPATIBLE_TOOLTIP_WRAP = 500
local ARCHIVED_SPACER = 10
local SIDEBAR_WIDTH = 400

---@class CPFWindow
---@field ID string
---@field StatusText ExtuiText?
local Window = {
    ID = "CPF_Preset_Manager",
}

---@param parent ExtuiTreeParent
function Window:DrawSidebar(parent)
    -- Toolbar
    if tonumber(MCM.Get("debug_level")) >= DEBUG_TOOLBAR_LEVEL then
        local btnRefresh = parent:AddButton(Loca.Get(Loca.Keys.UI_BUTTON_REFRESH))
        btnRefresh.OnClick = function()
            State:RefreshPresets()
        end
        btnRefresh.SameLine = true
    end

    local btnImport = parent:AddButton(Loca.Get(Loca.Keys.UI_BUTTON_IMPORT))
    btnImport.OnClick = function()
        State:SetMode("IMPORT")
    end

    btnImport.SameLine = true

    local vSeparator = parent:AddText("|")
    vSeparator.SameLine = true
    vSeparator.TextWrapPos = 0

    local btnCreate = parent:AddButton(Loca.Get(Loca.Keys.UI_BUTTON_PRESET_CREATION))

    btnCreate.OnClick = function()
        -- TODO: Get actual character name
        State:CaptureCharacterData()
    end

    btnCreate.SameLine = true

    parent:AddSeparator()

    -- Preset List - reactive group that updates when Presets changes
    local listChild = parent:AddChildWindow("PresetList")

    local presetsTable = nil
    RenderHelper.CreateReactiveGroup(
        listChild,
        "PresetsList",
        State.Presets,
        ---@param group ExtuiGroup
        ---@param records PresetRecord[]
        function(group, records)
            local presetsCW = group:AddChildWindow("PresetsCW")
            presetsTable = presetsCW:AddTable("PresetsTable", 1)

            presetsTable:AddColumn("Name", "WidthStretch")
            -- Add header row
            local headerRow = presetsTable:AddRow()
            headerRow:AddCell():AddSeparatorText(Loca.Get(Loca.Keys.UI_HEADER_PRESET_LIST))

            -- Sort and separate presets
            local compatible, incompatible, archived = WindowHelpers.GetSortedPresets(records)

            if #compatible == 0 then
                local sepRow = presetsTable:AddRow()
                local noPresetsText = sepRow:AddCell():AddText(Loca.Get(Loca.Keys.UI_TEXT_NO_COMPATIBLE_PRESETS))
                noPresetsText.TextWrapPos = 0
            end

            for _, record in ipairs(compatible) do
                WindowHelpers.AddPresetRow(presetsTable, record, true)
            end

            if #incompatible > 0 then
                local sepRow = presetsTable:AddRow()
                local rowCell = sepRow:AddCell()
                local incompatibleSepText = rowCell:AddSeparatorText(Loca.Get(Loca.Keys.UI_TEXT_INCOMPATIBLE_PRESETS))
                local incompatibleSectionTooltip = incompatibleSepText:Tooltip()
                local incompatibleTooltipText = incompatibleSectionTooltip:AddText(
                    "    " .. Loca.Get(Loca.Keys.UI_TEXT_INCOMPATIBLE_PRESETS_TOOLTIP)
                )
                incompatibleTooltipText.TextWrapPos = INCOMPATIBLE_TOOLTIP_WRAP

                for _, record in ipairs(incompatible) do
                    WindowHelpers.AddPresetRow(presetsTable, record, false)
                end
            end

            if #archived > 0 then
                local archivedRow = presetsTable:AddRow()
                local archivedCell = archivedRow:AddCell()
                archivedCell:AddDummy(ARCHIVED_SPACER, ARCHIVED_SPACER)
                archivedCell:AddSeparator()
                archivedCell:AddDummy(ARCHIVED_SPACER, ARCHIVED_SPACER)
                local archivedHeader = archivedCell:AddCollapsingHeader(Loca.Get(Loca.Keys.UI_TEXT_ARCHIVED_PRESETS))
                local archivedPresetsTable = archivedHeader:AddTable("ArchivedPresetsTable", 1)
                archivedHeader:SetColor("Header", UIColors.BUTTON_DISABLED)
                archivedHeader:SetColor("Text", UIColors.TEXT_DISABLED)
                archivedHeader.DefaultOpen = false

                for _, record in ipairs(archived) do
                    WindowHelpers.AddPresetRow(archivedPresetsTable, record, false)
                end
            end

            ---@type ExtuiButton?
            local activeProfileButton = nil
            -- TODO: Refactor UI styling in general post release, this is gross
            ---@param selected PresetRecord?
            State.SelectedPreset:Subscribe(function(selected)
                activeProfileButton = WindowHelpers.UpdateActivePresetButton(presetsTable, selected)
            end)

            ---@param mode string
            State.ViewMode:Subscribe(function(mode)
                local createPrefix = ""
                if mode == "CREATE" then createPrefix = "> " end
                btnCreate.Label = createPrefix .. Loca.Get(Loca.Keys.UI_BUTTON_PRESET_CREATION)
                local importPrefix = ""
                if mode == "IMPORT" then importPrefix = "> " end
                btnImport.Label = importPrefix .. Loca.Get(Loca.Keys.UI_BUTTON_IMPORT)

                -- Dumb button might not exist anymore
                -- bg3-lint: allow BG3-IGNORED-PCALL -- Late mode updates can target a destroyed button.
                -- Expected error: the button can be destroyed before a late mode update arrives.
                pcall(function()
                    if mode ~= "VIEW" and activeProfileButton then
                        activeProfileButton:SetColor("Button", UIColors.BUTTON)
                    end
                end)
            end)
        end
    )
end

---@param window ExtuiWindow
function Window:RenderCPF(window)
    -- local window = Ext.IMGUI.NewWindow("Character Preset Framework")

    -- Status bar (at the top)
    -- TODO: Add some distinctive color to the status bar?
    local statusText = self.StatusText
    if not statusText then
        statusText = window:AddText("")
        self.StatusText = statusText
        statusText.TextWrapPos = 0
    end
    statusText.Label = State.StatusMessage:GetValue() or ""
    State.StatusMessage:Subscribe(function(msg)
        local currentStatusText = self.StatusText --[[@as ExtuiText]]
        currentStatusText.Label = msg or ""
    end)

    -- Main Layout Table
    local layoutTable = window:AddTable("MainLayout", 2)
    layoutTable.Borders = true
    layoutTable:AddColumn("Sidebar", "WidthFixed", SIDEBAR_WIDTH)
    layoutTable:AddColumn("Content", "WidthStretch")

    local row = layoutTable:AddRow()

    -- Left Column
    local cellLeft = row:AddCell()
    self:DrawSidebar(cellLeft)

    -- Right Column - Use reactive group that updates when ViewMode changes
    local cellRight = row:AddCell()

    RenderHelper.CreateReactiveGroup(
        cellRight,
        "ModeContent",
        State.ViewMode,
        ---@param group ExtuiGroup
        ---@param currentMode string
        function(group, currentMode)
            -- local modeCW = group:AddChildWindow("ModeCW")
            local modeRenderer = Modes[currentMode]

            if modeRenderer and modeRenderer.Render then
                modeRenderer:Render(group)
            else
                local unknownModeText = group:AddText(Loca.Format(Loca.Keys.UI_ERROR_UNKNOWN_MODE, currentMode))
                unknownModeText.TextWrapPos = 0
            end
        end
    )
end

return Window
