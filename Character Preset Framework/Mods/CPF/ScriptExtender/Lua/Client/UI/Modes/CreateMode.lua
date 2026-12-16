---@type State
local State = Ext.Require("Client/UI/State.lua")
local RenderHelper = Ext.Require("Client/UI/RenderHelper.lua")
---@type CreateModeHelpers
local CreateModeHelpers = Ext.Require("Client/UI/Modes/CreateModeHelpers.lua")

local CreateMode = {}

function CreateMode:Render(parent)
    -- Wrap entire content in a managed group
    RenderHelper.CreateManagedGroup(
        parent,
        "CreateModeContent",
        ---@param g ExtuiGroup
        function(g)
            local createHeaderText = g:AddText(Loca.Get(Loca.Keys.UI_CREATE_HEADER))
            createHeaderText.TextWrapPos = 0
            g:AddSeparator()

            RenderHelper.CreateReactiveGroup(
                g,
                "CopySourceCombo",
                State.CopySources,
                ---@param comboGroup ExtuiGroup
                ---@param sources CopySource[]
                function(comboGroup, sources)
                    CreateModeHelpers.RenderCopySourceCombo(comboGroup, sources)
                end
            )

            RenderHelper.CreateReactiveGroup(
                g,
                "CompatibilityLine",
                State.CapturedData,
                ---@param group ExtuiGroup
                ---@param capturedData PresetData|nil
                function(group, capturedData)
                    CreateModeHelpers.RenderCompatibilityLine(group, capturedData)
                end
            )

            -- Create reactive group for input fields that updates when NewPresetData changes
            RenderHelper.CreateReactiveGroup(
                g,
                "PresetInputFields",
                State.NewPresetData,
                ---@param inputGroup ExtuiGroup
                ---@param presetData NewPresetForm
                function(inputGroup, presetData)
                    CreateModeHelpers.RenderInputFields(inputGroup, presetData)
                end
            )

            CreateModeHelpers.RenderActionButtons(g)

            g:AddSeparator()
            local detailsCH = g:AddCollapsingHeader(Loca.Get(Loca.Keys.UI_HEADER_CAPTURED_ATTRIBUTES))
            detailsCH.DefaultOpen = false

            -- Create reactive preview that updates when CapturedData changes
            RenderHelper.CreateReactiveGroup(
                detailsCH,
                "CapturedDataPreview",
                State.CapturedData,
                ---@param previewGroup ExtuiGroup
                ---@param capturedData PresetData|nil
                function(previewGroup, capturedData)
                    CreateModeHelpers.RenderCapturedDataPreview(previewGroup, capturedData)
                end
            )
        end
    )
end

return CreateMode
