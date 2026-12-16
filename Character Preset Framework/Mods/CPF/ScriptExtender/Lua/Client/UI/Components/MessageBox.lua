---@enum MessageBoxMode
MessageBoxMode = {
    Ok = "ok",
    OkCancel = "okcancel",
    YesNo = "yesno",
    YesNoCancel = "yesnocancel",
}

local CONTEXT_ID_MAX = 1000000
local POPUP_SIZE = 600
local DIALOG_SPACING = 5
local COLOR_MAX = 255
local MESSAGE_TEXT_GRAY = 200
local MESSAGE_TEXT_ALPHA = 0.9
local BUTTON_COLOR_RED = 117
local BUTTON_COLOR_GREEN = 140
local BUTTON_COLOR_BLUE = 74
local BUTTON_ALPHA = 0.33

---@class MessageBox
---@field Title string The title of the message box
---@field Message string The message to display
---@field Mode MessageBoxMode The mode of the message box (determines which buttons are shown)
---@field PopupDialog ExtuiPopup|nil The IMGUI popup group
---@field OkCallback function|nil Callback function for the OK button
---@field CancelCallback function|nil Callback function for the Cancel button
---@field YesCallback function|nil Callback function for the Yes button
---@field NoCallback function|nil Callback function for the No button
---@field OkLabel string|nil The text for the OK button
---@field CancelLabel string|nil The text for the Cancel button
---@field YesLabel string|nil The text for the Yes button
---@field NoLabel string|nil The text for the No button
---@field ModUUID string|nil The UUID of the mod that owns this message box (for context ID generation)
---@field ContextId string|nil A custom context ID for this message box
MessageBox = {}

---Creates a new MessageBox instance
---@param title string The title of the message box
---@param message string The message to display
---@param mode MessageBoxMode The mode of the message box (determines which buttons are shown)
---@param modUUID string|nil The UUID of the mod that owns this message box
---@param contextId string|nil A custom context ID for this message box
---@return MessageBox
function MessageBox:Create(title, message, mode, modUUID, contextId)
    local instance = {
        Title = title or "Confirmation",
        Message = message or "",
        Mode = mode or MessageBoxMode.Ok,
        PopupGroup = nil,
        OkCallback = nil,
        CancelCallback = nil,
        YesCallback = nil,
        NoCallback = nil,
        OkLabel = nil,
        CancelLabel = nil,
        YesLabel = nil,
        NoLabel = nil,
        ModUUID = modUUID or ModuleUUID,
        ContextId = contextId or ("MessageBox_" .. tostring(math.random(CONTEXT_ID_MAX))),
    }

    setmetatable(instance, { __index = self })
    return instance
end

---Sets the callback function for the OK button
---@param callback function The callback function
---@return MessageBox
function MessageBox:SetOkCallback(callback)
    self.OkCallback = callback
    return self
end

---Sets the callback function for the Cancel button
---@param callback function The callback function
---@return MessageBox
function MessageBox:SetCancelCallback(callback)
    self.CancelCallback = callback
    return self
end

---Sets the callback function for the Yes button
---@param callback function The callback function
---@return MessageBox
function MessageBox:SetYesCallback(callback)
    self.YesCallback = callback
    return self
end

---Sets the callback function for the No button
---@param callback function The callback function
---@return MessageBox
function MessageBox:SetNoCallback(callback)
    self.NoCallback = callback
    return self
end

---@param label string The text for the OK button
---@return MessageBox
function MessageBox:SetOkLabel(label)
    if not label or label == "" then return self end
    self.OkLabel = label
    return self
end

---@param label string The text for the Cancel button
---@return MessageBox
function MessageBox:SetCancelLabel(label)
    if not label or label == "" then return self end
    self.CancelLabel = label
    return self
end

---@param label string The text for the Yes button
---@return MessageBox
function MessageBox:SetYesLabel(label)
    if not label or label == "" then return self end
    self.YesLabel = label
    return self
end

---@param label string The text for the No button
---@return MessageBox
function MessageBox:SetNoLabel(label)
    if not label or label == "" then return self end
    self.NoLabel = label
    return self
end

---Shows the message box
---@param parentGroup ExtuiTreeParent|nil The parent IMGUI group to attach the popup to
---@return MessageBox|nil
function MessageBox:Show(parentGroup)
    -- FIXME: If a popup is already shown, destroy it first (not working)
    xpcall(function()
        if self.PopupDialog then self.PopupDialog:Destroy() end
    end, function(err) end)

    -- Create the popup group - either attached to a parent or as a standalone popup
    local group = parentGroup
    if not group then
        CPFWarn(0, "No parent group provided for MessageBox.")
        return nil
    end

    local popup = group:AddPopup(self.ContextId .. "_Popup")
    self.PopupDialog = popup
    popup:SetSizeConstraints({ POPUP_SIZE, POPUP_SIZE })
    popup.IDContext = self.ModUUID .. "_" .. self.ContextId

    -- Add title text
    local titleText = popup:AddText(self.Title)
    titleText:SetColor("Text", Color.NormalizedRGBA(COLOR_MAX, COLOR_MAX, COLOR_MAX, 1))
    titleText.TextWrapPos = 0

    -- Add separator
    popup:AddSeparator()

    -- Add message text
    local messageText = popup:AddText(self.Message)
    messageText:SetColor(
        "Text",
        Color.NormalizedRGBA(MESSAGE_TEXT_GRAY, MESSAGE_TEXT_GRAY, MESSAGE_TEXT_GRAY, MESSAGE_TEXT_ALPHA)
    )
    messageText.TextWrapPos = 0

    popup:AddDummy(0, DIALOG_SPACING)

    -- Add buttons based on mode
    if self.Mode == MessageBoxMode.Ok then
        self:AddOkButton()
    elseif self.Mode == MessageBoxMode.OkCancel then
        self:AddOkButton()
        self:AddCancelButton(true) -- true means same line
    elseif self.Mode == MessageBoxMode.YesNo then
        self:AddYesButton()
        self:AddNoButton(true) -- true means same line
    elseif self.Mode == MessageBoxMode.YesNoCancel then
        self:AddYesButton()
        self:AddNoButton(true)
        self:AddCancelButton(true)
    end

    -- Open the popup
    popup:Open()

    return self
end

---Adds an OK button to the popup
---@return ExtuiButton|nil The button object
function MessageBox:AddOkButton()
    local popup = self.PopupDialog
    if not popup then return nil end
    local buttonText = self.OkLabel or Loca.Get(Loca.Keys.UI_BUTTON_OK) or "OK"
    local button = popup:AddButton(buttonText)
    button.IDContext = self.ModUUID .. "_" .. self.ContextId .. "_OkButton"
    button:SetColor(
        "Button",
        Color.NormalizedRGBA(BUTTON_COLOR_RED, BUTTON_COLOR_GREEN, BUTTON_COLOR_BLUE, BUTTON_ALPHA)
    )
    button.OnClick = function()
        if self.OkCallback then self.OkCallback() end
        self:Close()
    end
    return button
end

---Adds a Cancel button to the popup
---@param sameLine boolean|nil Whether the button should be on the same line as the previous element
---@return ExtuiButton|nil The button object
function MessageBox:AddCancelButton(sameLine)
    local popup = self.PopupDialog
    if not popup then return nil end
    local buttonText = self.CancelLabel or Loca.Get(Loca.Keys.UI_BUTTON_CANCEL) or "Cancel"
    local button = popup:AddButton(buttonText)
    button.IDContext = self.ModUUID .. "_" .. self.ContextId .. "_CancelButton"
    if sameLine then button.SameLine = true end
    button.OnClick = function()
        if self.CancelCallback then self.CancelCallback() end
        self:Close()
    end
    return button
end

---Adds a Yes button to the popup
---@return ExtuiButton|nil The button object
function MessageBox:AddYesButton()
    local popup = self.PopupDialog
    if not popup then return nil end
    local buttonText = self.YesLabel or Loca.Get(Loca.Keys.UI_BUTTON_YES) or "Yes"
    local button = popup:AddButton(buttonText)
    button.IDContext = self.ModUUID .. "_" .. self.ContextId .. "_YesButton"
    button.OnClick = function()
        if self.YesCallback then self.YesCallback() end
        self:Close()
    end
    return button
end

---Adds a No button to the popup
---@param sameLine boolean|nil Whether the button should be on the same line as the previous element
---@return ExtuiButton|nil The button object
function MessageBox:AddNoButton(sameLine)
    local popup = self.PopupDialog
    if not popup then return nil end
    local buttonText = self.NoLabel or Loca.Get(Loca.Keys.UI_BUTTON_NO) or "No"
    local button = popup:AddButton(buttonText)
    button.IDContext = self.ModUUID .. "_" .. self.ContextId .. "_NoButton"
    if sameLine then button.SameLine = true end
    button.OnClick = function()
        if self.NoCallback then self.NoCallback() end
        self:Close()
    end
    return button
end

---Closes the message box
function MessageBox:Close()
    if self.PopupDialog then
        -- Closing after the UI has already destroyed the popup can raise.
        xpcall(function()
            self.PopupDialog:Destroy()
            self.PopupDialog = nil
        end, function(err) end)
    end
end

return MessageBox
