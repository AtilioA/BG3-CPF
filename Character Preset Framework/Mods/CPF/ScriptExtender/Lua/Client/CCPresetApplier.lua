---Applies presets to the player during Character Creation (CC).
---CC ignores writes to its definition components, so every change goes through its view model.
---@class CCPresetApplier
CCPresetApplier = {}

local VISUAL = "CharacterCreationAppearanceVisual"
local SHARED_VISUAL = "CharacterCreationSharedVisual"
local MATERIAL = "CharacterCreationAppearanceMaterial"
local ACCESSORY_SET = "CharacterCreationAccessorySet"
local COLOR = "ColorDefinition"

local PIERCING_SLOT = "Piercing"
local GUARDIAN_STEP = "Companion"
local BODY_COMBINATIONS = 4
-- Waits in milliseconds: tick length varies with the frame rate (6-33 ms observed).
local LAND_TIMEOUT = 1500
local SETTLE_TIME = 200
local PASS_TIMEOUT = 400
-- Presets store sliders as 0-1, the view model as 0-100.
local SLIDER_SCALE = 100
local SLIDER_TOLERANCE = 0.006

---@class CCPicker
---@field List string View model collection
---@field Selected string View model property

---@class CCValuePicker : CCPicker
---@field Bank ExtResourceManagerType
---@field Row integer? Position in Elements
---@field Field string

---@type table<string, CCPicker>
local SLOTS = {
    Head = { List = "SelectableHeads", Selected = "SelectedHead" },
    Hair = { List = "SelectableHair", Selected = "SelectedHair" },
    Beard = { List = "SelectableBeards", Selected = "SelectedBeard" },
    Horns = { List = "SelectableHorns", Selected = "SelectedHorn" },
    Tail = { List = "SelectableTail", Selected = "SelectedTail" },
    DragonbornTop = { List = "SelectableTopOfHead", Selected = "SelectedTopOfHead" },
    DragonbornChin = { List = "SelectableChin", Selected = "SelectedChin" },
    DragonbornJaw = { List = "SelectableJaw", Selected = "SelectedJaw" },
    ["Private Parts"] = { List = "SelectableGenitals", Selected = "SelectedGenitals" },
    [PIERCING_SLOT] = { List = "SelectablePiercings", Selected = "SelectedPiercing" },
}

---@type CCPicker
local RACE_PICKER = { List = "SelectableRaces", Selected = "SelectedRace" }
---@type CCPicker
local SUBRACE_PICKER = { List = "SelectableSubRaces", Selected = "SelectedSubRace" }

---@type CCValuePicker[]
local VALUES = {
    {
        List = "SelectableSkinColours",
        Selected = "SelectedSkinColour",
        Bank = "CharacterCreationSkinColor",
        Field = "SkinColor",
    },
    {
        List = "SelectableHairColours",
        Selected = "SelectedHairColour",
        Bank = "CharacterCreationHairColor",
        Field = "HairColor",
    },
    {
        List = "SelectableEyeColours",
        Selected = "SelectedEyeColour",
        Bank = "CharacterCreationEyeColor",
        Field = "EyeColor",
    },
    {
        List = "SelectableEyeColours",
        Selected = "SelectedHeterochromiaEyeColour",
        Bank = "CharacterCreationEyeColor",
        Field = "SecondEyeColor",
    },
    { List = "SelectableTattoos", Selected = "SelectedTattoo", Bank = MATERIAL, Row = 1, Field = "Material" },
    { List = "SelectableMakeup", Selected = "SelectedMakeup", Bank = MATERIAL, Row = 2, Field = "Material" },
    { List = "SelectableScales", Selected = "SelectedScales", Bank = MATERIAL, Row = 3, Field = "Material" },
    { List = "SelectableScars", Selected = "SelectedScar", Bank = MATERIAL, Row = 6, Field = "Material" },
    { List = "SelectableTattooColours", Selected = "SelectedTattooColour", Bank = COLOR, Row = 1, Field = "Color" },
    { List = "SelectableMakeupColours", Selected = "SelectedMakeupColour", Bank = COLOR, Row = 2, Field = "Color" },
    { List = "SelectablePassiveColours", Selected = "SelectedPassiveColour", Bank = COLOR, Row = 3, Field = "Color" },
    {
        List = "SelectableHighlightColours",
        Selected = "SelectedHighlightColour",
        Bank = COLOR,
        Row = 4,
        Field = "Color",
    },
    { List = "SelectableGrayingColours", Selected = "SelectedGrayingColour", Bank = COLOR, Row = 5, Field = "Color" },
    {
        List = "SelectableLipsMakeupColours",
        Selected = "SelectedLipsMakeupColour",
        Bank = COLOR,
        Row = 7,
        Field = "Color",
    },
    { List = "SelectableHornColours", Selected = "SelectedHornColour", Bank = COLOR, Row = 8, Field = "Color" },
    { List = "SelectableHornTipColours", Selected = "SelectedHornTipColour", Bank = COLOR, Row = 9, Field = "Color" },
}

---@type table<integer, string> Elements row to view model group
local TINT_GROUPS = {
    [1] = "AppearanceTattoos",
    [2] = "AppearanceMakeup",
    [4] = "AppearanceHairHighlights",
    [5] = "AppearanceHairGraying",
    [7] = "AppearanceLipsMakeup",
}
-- Order of ColorOptions.
local TINT_FIELDS = { "ColorIntensity", "MetallicTint", "GlossyTint" }
-- Order of AdditionalChoices. The misspelling is the game's.
local SCALARS = {
    "ApperanceScalarVitiligo",
    "ApperanceScalarFreckles",
    "ApperanceScalarAge",
    "ApperanceScalarFrecklesIntensity",
}

---@class CCItem
---@field Name string
---@field Guid string
---@field IsNull boolean?

---@class CCOption
---@field Value number|boolean

---@class CCCommand
---@field Execute fun(self: CCCommand, parameter: CCOption?)

---@class CCOrigin
---@field IsLockedAppearance boolean

--- The parts of the CC view model that this file uses. Item lists are read through listOf.
---@class CCViewModel
---@field CharacterCreationStep string
---@field CanEditBodyTypeAndShape boolean
---@field HeterochromiaEnabled boolean
---@field SelectedOrigin CCOrigin?
---@field SelectedPiercing CCItem?
---@field SkinColorOptions CCOption[]
---@field EyeColorOptions CCOption[]
---@field ValueChanged CCCommand
---@field AppearanceValueChanged CCCommand
---@field SelectNextBodyType CCCommand
---@field DisableHeterochromia CCCommand
---@field SetProperty fun(self: CCViewModel, property: string, item: CCItem)

---@class CCWidget
---@field Name string
---@field DataContext CCViewModel

---@class CCWidgetParent
---@field ChildrenCount integer
---@field Child fun(self: CCWidgetParent, index: integer): CCWidget?

---@class CCNamedResource
---@field DisplayName TranslatedString
---@field SlotName string?

---@class CCApplyResult
---@field Success boolean
---@field Error string?
---@field NotApplied string[] Names of the content that CC did not take

---@class CCApplyJob
---@field Want PresetData
---@field Slots table<string, string[]> Wanted visuals by slot
---@field HasMissingVisuals boolean
---@field Tries table<string, integer> Attempts by Selected* property
---@field HasChanged boolean Whether the current pass set anything
---@field NotApplied string[]
---@field RestoreSet fun()? Puts a borrowed piercing set back
---@field OnDone fun(result: CCApplyResult)

---@type CCApplyJob?
local activeJob
---@type PresetData?
local previousLook

---@param job CCApplyJob
---@param errorMessage string?
local function finish(job, errorMessage)
    if activeJob ~= job then return end
    activeJob = nil
    if job.RestoreSet then job.RestoreSet() end
    job.OnDone({ Success = errorMessage == nil, Error = errorMessage, NotApplied = job.NotApplied })
end

-- A Lua reset would otherwise leave the borrowed piercing set changed.
Ext.Events.Shutdown:Subscribe(function()
    if activeJob and activeJob.RestoreSet then activeJob.RestoreSet() end
end)

---@return CCViewModel?
local function findViewModel()
    -- bg3-lint: allow BG3-NOESIS-DEFER -- Only onViewModel calls this, inside Ext.UI.Defer.
    local content = Ext.UI.GetRoot():Find("ContentRoot") --[[@as CCWidgetParent]]
    for i = 1, content.ChildrenCount do
        local child = content:Child(i)
        if child and (child.Name == "CharacterCreation" or child.Name == "CharacterCreation_c") then
            return child.DataContext
        end
    end
    return nil
end

--- Run one change against the view model, then continue on the client tick.
---@param job CCApplyJob
---@param change fun(dc: CCViewModel): string? Returns an error message to stop
---@param continue fun()
local function onViewModel(job, change, continue)
    Ext.UI.Defer(function()
        if activeJob ~= job then return end
        -- pcall: a borrowed piercing set must be restored even if the view model rejects an access.
        local ok, err = pcall(function()
            local dc = findViewModel()
            if not dc then return Loca.Get(Loca.Keys.CC_ERROR_CLOSED) end
            -- On the guardian's page the same properties edit the guardian.
            if tostring(dc.CharacterCreationStep) == GUARDIAN_STEP then
                return Loca.Get(Loca.Keys.CC_ERROR_GUARDIAN_PAGE)
            end
            return change(dc)
        end)
        Ext.OnNextTick(function()
            if err then
                finish(job, tostring(err))
                return
            end
            if ok and activeJob == job then continue() end
        end)
    end)
end

--- Continue as soon as the condition holds or the time runs out.
---@param job CCApplyJob
---@param timeout integer Milliseconds
---@param condition fun(current: PresetData): boolean
---@param continue fun(met: boolean, current: PresetData)
local function waitFor(job, timeout, condition, continue)
    local start = Ext.Utils.MonotonicTime()
    ---@type integer
    local subscription
    subscription = Ext.Events.Tick:Subscribe(function()
        ---@type PresetData?
        local current
        if activeJob == job then current = CCA.ExtractFromCC() end
        local met = current ~= nil and condition(current)
        if current and not met and Ext.Utils.MonotonicTime() - start < timeout then return end
        Ext.Events.Tick:Unsubscribe(subscription)
        if not current then
            finish(job, Loca.Get(Loca.Keys.CC_ERROR_CLOSED))
            return
        end
        continue(met, current)
    end)
end

---@return boolean
local function never()
    return false
end

---@param uuid string?
---@return boolean
local function isSet(uuid)
    return uuid ~= nil and uuid ~= "" and uuid ~= Constants.NULL_UUID
end

---@param a string?
---@param b string?
---@return boolean
local function sameId(a, b)
    return (a or ""):lower() == (b or ""):lower()
end

---@param dc CCViewModel
---@param picker CCPicker
---@return CCItem[]
local function listOf(dc, picker)
    return dc[picker.List] --[[@as CCItem[] ]]
end

---@param uuid string
---@param bank ExtResourceManagerType
---@return string? name
local function resourceName(uuid, bank)
    local resource = Ext.StaticData.Get(uuid, bank) --[[@as CCNamedResource?]]
    return resource and Ext.Loca.GetTranslatedString(resource.DisplayName.Handle.Handle)
end

---@param uuid string
---@return CCNamedResource?
local function getVisual(uuid)
    return (Ext.StaticData.Get(uuid, VISUAL) or Ext.StaticData.Get(uuid, SHARED_VISUAL)) --[[@as CCNamedResource?]]
end

---@param uuid string
---@return string
local function visualName(uuid)
    return resourceName(uuid, VISUAL) or resourceName(uuid, SHARED_VISUAL) or uuid
end

---@param visuals string[]
---@return table<string, string[]> slots
---@return boolean hasMissing
local function groupBySlot(visuals)
    ---@type table<string, string[]>
    local slots = {}
    local hasMissing = false
    for _, uuid in ipairs(visuals) do
        if isSet(uuid) then
            local visual = getVisual(uuid)
            if visual then
                local slot = tostring(visual.SlotName)
                slots[slot] = slots[slot] or {}
                table.insert(slots[slot], uuid:lower())
            else
                hasMissing = true
            end
        end
    end
    return slots, hasMissing
end

---@param wanted string[]
---@param current string[]
---@param all boolean Whether every wanted visual is required
---@return boolean
local function hasVisuals(wanted, current, all)
    ---@type table<string, boolean>
    local present = {}
    for _, uuid in ipairs(current) do
        present[uuid] = true
    end
    for _, uuid in ipairs(wanted) do
        if all and not present[uuid] then return false end
        if not all and present[uuid] then return true end
    end
    return all and #wanted == #current
end

---@param appearance CCAData
---@param picker CCValuePicker
---@return string?
local function readValue(appearance, picker)
    ---@type table<string, any>?
    local source = appearance
    if picker.Row then source = (appearance.Elements or {})[picker.Row] end
    return source and source[picker.Field]
end

--- The dummy may keep a second eye colour while the feature is off.
---@param appearance CCAData
---@return boolean
local function hasTwoEyeColors(appearance)
    return isSet(appearance.SecondEyeColor) and not sameId(appearance.SecondEyeColor, appearance.EyeColor)
end

---@param job CCApplyJob
---@param picker CCValuePicker
---@param current CCAData
---@return string? uuid Value still to set
local function pendingValue(job, picker, current)
    local want = job.Want.CCAppearance
    if picker.Field == "SecondEyeColor" and not hasTwoEyeColors(want) then return nil end
    local uuid = readValue(want, picker)
    if not uuid or not isSet(uuid) or sameId(uuid, readValue(current, picker)) then return nil end
    return uuid
end

--- Select the next candidate, because names are not unique.
---@param job CCApplyJob
---@param dc CCViewModel
---@param property string
---@param candidates CCItem[]
local function selectNext(job, dc, property, candidates)
    local try = (job.Tries[property] or 0) + 1
    -- Lists can lag behind a race change, so each candidate gets a second try.
    if try > #candidates * 2 then return end
    job.Tries[property] = try
    job.HasChanged = true
    dc:SetProperty(property, candidates[(try - 1) % #candidates + 1])
end

---@param list CCItem[]
---@param names table<string, boolean>
---@return CCItem[]
local function itemsByName(list, names)
    ---@type CCItem[]
    local found = {}
    for i = 1, #list do
        if names[Ext.Loca.GetTranslatedString(list[i].Name)] then table.insert(found, list[i]) end
    end
    return found
end

---@param list CCItem[]
---@return CCItem[]
local function emptyItems(list)
    for i = 1, #list do
        if list[i].IsNull then return { list[i] } end
    end
    return {}
end

--- Borrow an unselected accessory set to apply any number of piercings.
---@param job CCApplyJob
---@param dc CCViewModel
---@param piercings string[]
local function applyPiercings(job, dc, piercings)
    local picker = SLOTS[PIERCING_SLOT]
    local list = listOf(dc, picker)
    if job.RestoreSet then
        job.RestoreSet()
        job.RestoreSet = nil
    end
    -- The first item is "None". It has no IsNull flag.
    if #piercings == 0 then
        selectNext(job, dc, picker.Selected, { list[1] })
        return
    end

    local selected = dc.SelectedPiercing
    local selectedId = selected and tostring(selected.Guid)
    for i = 2, #list do
        local id = tostring(list[i].Guid)
        local set = id ~= selectedId and Ext.StaticData.Get(id, ACCESSORY_SET) --[[@as ResourceCharacterCreationAccessorySet?]]
        if set then
            ---@type string[]
            local original = {}
            for _, uuid in ipairs(set.VisualUUID) do
                table.insert(original, uuid)
            end
            job.RestoreSet = function()
                local borrowed = Ext.StaticData.Get(id, ACCESSORY_SET) --[[@as ResourceCharacterCreationAccessorySet]]
                borrowed.VisualUUID = original
            end
            set.VisualUUID = piercings
            selectNext(job, dc, picker.Selected, { list[i] })
            return
        end
    end
end

---@param job CCApplyJob
---@param slot string
---@param current table<string, string[]>
---@return boolean
local function isSlotDone(job, slot, current)
    local wanted = job.Slots[slot]
    if wanted then return hasVisuals(wanted, current[slot] or {}, slot == PIERCING_SLOT) end
    if slot == "Head" or slot == "Private Parts" or not current[slot] then return true end
    -- A preset without any usable visual says nothing about the other slots.
    if next(job.Slots) == nil then return true end
    -- A missing visual has no known slot. It may be the hair, so do not make the character bald.
    return slot == "Hair" and job.HasMissingVisuals
end

---@param wanted string[] Empty when the slot should be cleared
---@param slot string
---@param current string[]
---@return string
local function describeSlot(wanted, slot, current)
    ---@type string[]
    local names = {}
    for _, uuid in ipairs(wanted) do
        if not hasVisuals({ uuid }, current, false) then table.insert(names, visualName(uuid)) end
    end
    if #names == 0 then names = { Loca.Get(Loca.Keys.VALUE_NONE) } end
    return string.format("%s (%s)", table.concat(names, ", "), slot)
end

--- List what still differs from the preset, by name. Content that is not installed is left out.
---@param job CCApplyJob
---@param current CCAData
---@return string[] names
local function getRemaining(job, current)
    ---@type string[]
    local names = {}
    local currentSlots = groupBySlot(current.Visuals)
    for slot in pairs(SLOTS) do
        if not isSlotDone(job, slot, currentSlots) then
            table.insert(names, describeSlot(job.Slots[slot] or {}, slot, currentSlots[slot] or {}))
        end
    end
    for _, picker in ipairs(VALUES) do
        local uuid = pendingValue(job, picker, current)
        local name = uuid and resourceName(uuid, picker.Bank)
        if name then table.insert(names, name) end
    end
    table.sort(names)
    return names
end

---@param job CCApplyJob
---@param dc CCViewModel
---@param current CCAData
local function applySlots(job, dc, current)
    local currentSlots = groupBySlot(current.Visuals)
    for slot, picker in pairs(SLOTS) do
        if not isSlotDone(job, slot, currentSlots) then
            local wanted = job.Slots[slot]
            if slot == PIERCING_SLOT then
                applyPiercings(job, dc, wanted or {})
            elseif not wanted then
                selectNext(job, dc, picker.Selected, emptyItems(listOf(dc, picker)))
            else
                ---@type table<string, boolean>
                local names = {}
                for _, uuid in ipairs(wanted) do
                    names[visualName(uuid)] = true
                end
                selectNext(job, dc, picker.Selected, itemsByName(listOf(dc, picker), names))
            end
        end
    end
end

---@param job CCApplyJob
---@param dc CCViewModel
---@param current CCAData
local function applyValues(job, dc, current)
    local twoEyeColors = hasTwoEyeColors(job.Want.CCAppearance)
    if dc.HeterochromiaEnabled ~= twoEyeColors then
        dc.HeterochromiaEnabled = twoEyeColors
        -- The checkbox runs this command as well, but only when it is turned off.
        if not twoEyeColors then dc.DisableHeterochromia:Execute() end
    end
    for _, picker in ipairs(VALUES) do
        local uuid = pendingValue(job, picker, current)
        local name = uuid and resourceName(uuid, picker.Bank)
        if name then selectNext(job, dc, picker.Selected, itemsByName(listOf(dc, picker), { [name] = true })) end
    end
end

---@param want number?
---@param current number?
---@return boolean
local function isSliderOff(want, current)
    return want ~= nil and current ~= nil and math.abs(want - current) > SLIDER_TOLERANCE
end

---@param job CCApplyJob
---@param row integer
---@return table<string, number>
local function wantedTints(job, row)
    return ((job.Want.CCAppearance.Elements or {})[row] or {}) --[[@as table<string, number>]]
end

---@param job CCApplyJob
---@param current CCAData
---@return boolean
local function areSlidersDone(job, current)
    for index, value in ipairs(job.Want.CCAppearance.AdditionalChoices or {}) do
        if isSliderOff(value, current.AdditionalChoices[index]) then return false end
    end
    for row in pairs(TINT_GROUPS) do
        local currentTints = (current.Elements[row] or {}) --[[@as table<string, number>]]
        for field, value in pairs(wantedTints(job, row)) do
            if type(value) == "number" and isSliderOff(value, currentTints[field]) then return false end
        end
    end
    return true
end

---@param options CCOption[]
---@param tints table<string, number>
local function setTints(options, tints)
    for index, field in ipairs(TINT_FIELDS) do
        local option, tint = options[index], tints[field]
        if option and tint then
            if type(option.Value) == "number" then
                option.Value = tint * SLIDER_SCALE
            else
                -- Some entries are checkboxes.
                option.Value = tint > 0
            end
        end
    end
end

---@param job CCApplyJob
---@param dc CCViewModel
local function applySliders(job, dc)
    local want = job.Want.CCAppearance
    for index, property in ipairs(SCALARS) do
        local value = (want.AdditionalChoices or {})[index]
        local option = dc[property] --[[@as CCOption]]
        if value then option.Value = value * SLIDER_SCALE end
    end
    for row, group in pairs(TINT_GROUPS) do
        setTints(dc[group].ColorOptions --[[@as CCOption[] ]], wantedTints(job, row))
    end
    dc.AppearanceValueChanged:Execute()
end

--- Set what still differs, in passes: names are ambiguous and lists lag.
---@param job CCApplyJob
---@param isFirst boolean
local function runPass(job, isFirst)
    local current = CCA.ExtractFromCC()
    if not current then
        finish(job, Loca.Get(Loca.Keys.CC_ERROR_CLOSED))
        return
    end

    job.HasChanged = false
    onViewModel(job, function(dc)
        applySlots(job, dc, current.CCAppearance)
        applyValues(job, dc, current.CCAppearance)
    end, function()
        waitFor(job, PASS_TIMEOUT, function(now)
            return #getRemaining(job, now.CCAppearance) == 0
        end, function(done)
            -- The second pass also covers lists that were not ready in the first.
            if not done and (job.HasChanged or isFirst) then
                runPass(job, false)
                return
            end
            -- Sliders flush before materials, so they need a later update.
            onViewModel(job, function(dc)
                applySliders(job, dc)
            end, function()
                waitFor(job, PASS_TIMEOUT, function(now)
                    return areSlidersDone(job, now.CCAppearance)
                end, function(slidersDone, now)
                    job.NotApplied = getRemaining(job, now.CCAppearance)
                    if not slidersDone then table.insert(job.NotApplied, Loca.Get(Loca.Keys.CC_LABEL_SLIDERS)) end
                    finish(job)
                end)
            end)
        end)
    end)
end

--- The pickers list only the race's own skin and eye colours until these options are on.
---@param job CCApplyJob
local function applyLook(job)
    onViewModel(job, function(dc)
        for _, key in ipairs({ "SkinColorOptions", "EyeColorOptions" }) do
            local option = dc[key][1] --[[@as CCOption?]]
            if option and not option.Value then
                option.Value = true
                dc.ValueChanged:Execute(option)
            end
        end
    end, function()
        waitFor(job, SETTLE_TIME, never, function()
            runPass(job, true)
        end)
    end)
end

---@param stats CCStats
---@param want CCStats
---@return boolean
local function hasBody(stats, want)
    return stats.BodyType == want.BodyType and stats.BodyShape == want.BodyShape
end

--- CC offers only a "next body" command that takes no parameter.
---@param job CCApplyJob
---@param stepsLeft integer
local function applyBody(job, stepsLeft)
    local current = CCA.ExtractFromCC()
    if not current then
        finish(job, Loca.Get(Loca.Keys.CC_ERROR_CLOSED))
        return
    end
    if hasBody(current.CCStats, job.Want.CCStats) then
        applyLook(job)
        return
    end
    if stepsLeft == 0 then
        finish(job, Loca.Get(Loca.Keys.CC_ERROR_BODY))
        return
    end

    onViewModel(job, function(dc)
        dc.SelectNextBodyType:Execute()
    end, function()
        waitFor(job, LAND_TIMEOUT, function(now)
            return not hasBody(now.CCStats, current.CCStats)
        end, function()
            applyBody(job, stepsLeft - 1)
        end)
    end)
end

---@param list CCItem[]
---@param uuid string
---@return CCItem?
local function itemByGuid(list, uuid)
    for i = 1, #list do
        if sameId(tostring(list[i].Guid), uuid) then return list[i] end
    end
    return nil
end

--- Refuse before changing anything.
---@param want CCStats
---@param dc CCViewModel
---@return string? errorMessage
local function checkOffered(want, dc)
    local current = CCA.ExtractFromCC()
    if not current then return Loca.Get(Loca.Keys.CC_ERROR_CLOSED) end
    local origin = dc.SelectedOrigin
    if origin and origin.IsLockedAppearance then return Loca.Get(Loca.Keys.CC_ERROR_LOCKED) end
    if not itemByGuid(listOf(dc, RACE_PICKER), want.Race) then return Loca.Get(Loca.Keys.CC_ERROR_RACE) end
    if not hasBody(current.CCStats, want) and not dc.CanEditBodyTypeAndShape then
        return Loca.Get(Loca.Keys.CC_ERROR_BODY)
    end
    return nil
end

--- CC drops changes queued together with a race change, so each one must land first.
---@param job CCApplyJob
---@param field "Race"|"SubRace"
---@param picker CCPicker
---@param continue fun()
local function applyRace(job, field, picker, continue)
    ---@type string
    local uuid = job.Want.CCStats[field]
    local current = CCA.ExtractFromCC()
    if not current then
        finish(job, Loca.Get(Loca.Keys.CC_ERROR_CLOSED))
        return
    end
    if not isSet(uuid) or sameId(current.CCStats[field], uuid) then
        continue()
        return
    end

    onViewModel(job, function(dc)
        local item = itemByGuid(listOf(dc, picker), uuid)
        if item then
            dc:SetProperty(picker.Selected, item)
            return nil
        end
        return Loca.Get(Loca.Keys.CC_ERROR_RACE)
    end, function()
        waitFor(job, LAND_TIMEOUT, function(now)
            return sameId(now.CCStats[field], uuid)
        end, function(met)
            if not met then
                finish(job, Loca.Get(Loca.Keys.CC_ERROR_RACE))
                return
            end
            -- The race's default appearance and subrace list arrive a little later.
            waitFor(job, SETTLE_TIME, never, continue)
        end)
    end)
end

--- Fill the rows that the preset should not change. A race or body change would reset them otherwise.
---@param data PresetData
---@param before PresetData
---@param keepMaterials integer[]
---@return PresetData
local function resolveRows(data, before, keepMaterials)
    local want = Table.deepcopy(data) --[[@as PresetData]]
    local rows = want.CCAppearance.Elements or {}
    local _, missing = PresetValidator.GetMissingContent(want.CCAppearance)
    for _, list in ipairs({ keepMaterials, missing }) do
        for _, row in ipairs(list) do
            rows[row] = before.CCAppearance.Elements[row] or rows[row]
        end
    end
    return want
end

--- Apply a preset to the player's character. Only one apply runs at a time.
---@param data PresetData
---@param keepMaterials integer[]?
---@param onDone fun(result: CCApplyResult)
function CCPresetApplier.Apply(data, keepMaterials, onDone)
    local before = CCA.ExtractFromCC()
    if activeJob or not before then
        local key = Loca.Keys.CC_ERROR_CLOSED
        if activeJob then key = Loca.Keys.CC_ERROR_BUSY end
        onDone({ Success = false, Error = Loca.Get(key), NotApplied = {} })
        return
    end

    local want = resolveRows(data, before, keepMaterials or {})
    local slots, hasMissing = groupBySlot(want.CCAppearance.Visuals or {})
    ---@type CCApplyJob
    local job = {
        Want = want,
        Slots = slots,
        HasMissingVisuals = hasMissing,
        Tries = {},
        HasChanged = false,
        NotApplied = {},
        OnDone = onDone,
    }
    activeJob = job

    onViewModel(job, function(dc)
        return checkOffered(want.CCStats, dc)
    end, function()
        previousLook = before
        applyRace(job, "Race", RACE_PICKER, function()
            applyRace(job, "SubRace", SUBRACE_PICKER, function()
                applyBody(job, BODY_COMBINATIONS - 1)
            end)
        end)
    end)
end

--- Return to the look from before the last apply. A failed undo can be tried again.
---@param onDone fun(result: CCApplyResult)
---@return boolean started
function CCPresetApplier.Undo(onDone)
    ---@type PresetData?
    local look = previousLook
    if not look then return false end
    CCPresetApplier.Apply(look, nil, function(result)
        if result.Success then
            previousLook = nil
        else
            previousLook = look
        end
        onDone(result)
    end)
    return true
end

return CCPresetApplier
