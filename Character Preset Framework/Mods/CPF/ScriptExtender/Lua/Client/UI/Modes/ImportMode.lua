---@type State
local State = Ext.Require("Client/UI/State.lua")
local RenderHelper = Ext.Require("Client/UI/RenderHelper.lua")
---@type ImportModeHelpers
local ImportModeHelpers = Ext.Require("Client/UI/Modes/ImportModeHelpers.lua")

local ImportMode = {}

local MIN_SE_VERSION = 30
local IMPORT_INPUT_WIDTH = 450
local IMPORT_INPUT_HEIGHT = 400

function ImportMode:Render(parent)
    -- Wrap entire content in a managed group
    RenderHelper.CreateManagedGroup(
        parent,
        "ImportModeContent",
        ---@param group ExtuiGroup
        ---@return boolean|nil
        function(group)
            if Ext.Utils.Version() < MIN_SE_VERSION then
                local errorText = group:AddText(Loca.Get(Loca.Keys.UI_ERROR_SE_VERSION))
                errorText.TextWrapPos = 0
                CPFWarn(1, "Import feature is still not available!")
                return false
            end
            local importPageText = group:AddText(Loca.Get(Loca.Keys.UI_IMPORT_PAGE))
            importPageText.TextWrapPos = 0
            local pasteJsonText = group:AddText(Loca.Get(Loca.Keys.UI_MSG_PASTE_JSON))
            pasteJsonText.TextWrapPos = 0

            local input = group:AddInputText("")
            input.Multiline = true
            input.SizeHint = { IMPORT_INPUT_WIDTH, IMPORT_INPUT_HEIGHT }
            input.Text = State.ImportBuffer:GetValue() --[[@as string]]
            input.OnChange = function()
                State.ImportBuffer:OnNext(input.Text)
            end

            -- Create reactive button group that updates when ImportBuffer changes
            RenderHelper.CreateReactiveGroup(
                group,
                "ImportButtonGroup",
                State.ImportBuffer,
                ---@param btnGroup ExtuiGroup
                ---@param buffer string
                function(btnGroup, buffer)
                    local parsedName = ImportModeHelpers.ParsePresetName(buffer)

                    ImportModeHelpers.RenderImportButton(btnGroup, parsedName)
                    ImportModeHelpers.RenderCancelButton(btnGroup)
                end
            )
        end
    )
end

return ImportMode
