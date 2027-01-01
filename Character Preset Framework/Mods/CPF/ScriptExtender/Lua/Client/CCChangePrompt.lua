---Asks before a preset changes race or body during Character Creation (CC), until the player opts out.
---The page is GUI/Pages/CPF_ConfirmChange.xaml, mounted by GUI/StateMachines.
---@class CCChangePrompt
CCChangePrompt = {}

local VM_TYPE = "CPF_ConfirmChangeVM"
local SKIP_VAR = "skip_cc_change_prompt"

---@class CCPromptCommand
---@field SetHandler fun(self: CCPromptCommand, handler: fun())

---@class CCPromptViewModel
---@field CPF_Visible boolean
---@field CPF_Title string
---@field CPF_Text string
---@field CPF_DoNotAskAgain boolean
---@field CPF_CurrentPlayer userdata? Gives the controller page its button icons
---@field CPF_ConfirmCommand CCPromptCommand
---@field CPF_CancelCommand CCPromptCommand

---@class CCPromptWidget
---@field Name string
---@field DataContext CCPromptViewModel|{ CurrentPlayer: userdata }|nil

---@class CCPromptStore
---@field RegisterVar fun(name: string, options: table): boolean

Ext.UI.RegisterType(VM_TYPE, {
    CPF_Visible = { Type = "Bool", Notify = true },
    CPF_Title = { Type = "String", Notify = true },
    CPF_Text = { Type = "String", Notify = true },
    CPF_DoNotAskAgain = { Type = "Bool", Notify = true },
    CPF_CurrentPlayer = { Type = "Object" },
    CPF_ConfirmCommand = { Type = "Command" },
    CPF_CancelCommand = { Type = "Command" },
})

local store = MCM.Store --[[@as CCPromptStore]]
store.RegisterVar(SKIP_VAR, {
    type = "boolean",
    default = false,
    storage = "json",
    -- Each player decides for themselves.
    storageConfig = { SyncToClient = false, SyncToServer = false },
})

--- Call only inside Ext.UI.Defer.
---@param name string Widget name without the controller suffix
---@return CCPromptWidget?
local function findWidget(name)
    -- bg3-lint: allow BG3-NOESIS-DEFER -- Callers run inside Ext.UI.Defer.
    local content = Ext.UI.GetRoot():Find("ContentRoot") --[[@as CCWidgetParent]]
    for i = 1, content.ChildrenCount do
        local child = content:Child(i) --[[@as CCPromptWidget?]]
        if child and (child.Name == name or child.Name == name .. "_c") then return child end
    end
    return nil
end

---@param confirmed boolean
---@param callback fun(confirmed: boolean)
local function close(confirmed, callback)
    Ext.UI.Defer(function()
        local widget = findWidget("CPF_ConfirmChange")
        local vm = widget and widget.DataContext --[[@as CCPromptViewModel?]]
        -- A double click must not answer twice.
        if not vm or not vm.CPF_Visible then return end
        vm.CPF_Visible = false
        local skipNextTime = confirmed and vm.CPF_DoNotAskAgain
        Ext.OnNextTick(function()
            if skipNextTime then MCM.Store.Set(SKIP_VAR, true) end
            callback(confirmed)
        end)
    end)
end

---@param presetName string
---@param changes string Race and body changes, as shown to the player
---@param callback fun(confirmed: boolean)
function CCChangePrompt.Ask(presetName, changes, callback)
    if MCM.Store.Get(SKIP_VAR) then
        callback(true)
        return
    end
    local title = Loca.Format(Loca.Keys.CC_PROMPT_TITLE, presetName)
    local text = changes .. "\n" .. Loca.Get(Loca.Keys.CC_PROMPT_UNDO)
    Ext.UI.Defer(function()
        local widget = findWidget("CPF_ConfirmChange")
        if not widget then
            -- Another mod replaced the CC screen's state, so use the game's box, without the check box.
            Ext.OnNextTick(function()
                RequestCCConfirmation(title .. "\n\n" .. text, callback)
            end)
            return
        end
        local vm = Ext.UI.Instantiate("se::" .. VM_TYPE) --[[@as CCPromptViewModel]]
        vm.CPF_Title = title
        vm.CPF_Text = text
        local cc = findWidget("CharacterCreation")
        if cc and cc.DataContext then vm.CPF_CurrentPlayer = cc.DataContext.CurrentPlayer end
        vm.CPF_ConfirmCommand:SetHandler(function()
            close(true, callback)
        end)
        vm.CPF_CancelCommand:SetHandler(function()
            close(false, callback)
        end)
        widget.DataContext = vm
        -- Shown last: the controller page takes focus when this changes.
        vm.CPF_Visible = true
    end)
end
