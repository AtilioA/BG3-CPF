--- Enums and helpers for CharacterCreationAppearance component values

--- @class CCAEnums
--- @field AdditionalChoices table<integer, CCAEnums.AdditionalChoiceValue>
--- @field Elements table<integer, string>
CCAEnums = {}

local ADDITIONAL_CHOICE_FRECKLES_WEIGHT = 3
local ADDITIONAL_CHOICE_OLDNESS = 4
local ELEMENT_SCALES = 3
local ELEMENT_HAIR_GRAYING = 4
local ELEMENT_HAIR_HIGHLIGHTS = 5
local ELEMENT_SCAR = 6
local ELEMENT_LIPS_MAKEUP = 7
local ELEMENT_HORNS_COLOR = 8
local ELEMENT_HORNS_TIP_COLOR = 9

---@alias CCAEnums.AdditionalChoiceValue
---| 'Vitiligo'
---| 'Freckles'
---| 'FrecklesWeight'
---| 'Oldness'

--- AdditionalChoices enum mapping
--- Index mapping: 1 - Vitiligo, 2 - Freckles, 3 - FrecklesWeight, 4 - Oldness
--- @enum CCAEnums.AdditionalChoices
CCAEnums.AdditionalChoices = {
    [1] = "Vitiligo",
    [2] = "Freckles",
    [ADDITIONAL_CHOICE_FRECKLES_WEIGHT] = "FrecklesWeight",
    [ADDITIONAL_CHOICE_OLDNESS] = "Oldness",
}

---@alias CCAEnums.ElementValue
---| 'FaceTats'
---| 'Makeup'
---| 'Scales'
---| 'HairGraying'
---| 'HairHighlights'
---| 'Scar'
---| 'LipsMakeup'
---| 'HornsColor'
---| 'HornsTipColor'

--- Elements enum mapping
--- 1 - Face tats, 2 - Makeup, 3 - Scales, 4 - Hair graying, 5 - Hair highlights, 6 - Scar, 7 - Lips makeup, 8 - Horns color, 9 - Horns tip color
--- @enum CCAEnums.Elements
CCAEnums.Elements = {
    [1] = "FaceTats",
    [2] = "Makeup",
    [ELEMENT_SCALES] = "Scales",
    [ELEMENT_HAIR_GRAYING] = "HairGraying",
    [ELEMENT_HAIR_HIGHLIGHTS] = "HairHighlights",
    [ELEMENT_SCAR] = "Scar",
    [ELEMENT_LIPS_MAKEUP] = "LipsMakeup",
    [ELEMENT_HORNS_COLOR] = "HornsColor",
    [ELEMENT_HORNS_TIP_COLOR] = "HornsTipColor",
}

--- Get the human-readable name for an AdditionalChoices index
--- @param index integer|nil
--- @return CCAEnums.AdditionalChoiceValue|nil
function CCAEnums.GetAdditionalChoiceName(index)
    if type(index) ~= "number" then return nil end
    return CCAEnums.AdditionalChoices[index]
end

--- Get the human-readable name for an Elements index
--- @param index integer|nil
--- @return CCAEnums.ElementValue|nil
function CCAEnums.GetElementName(index)
    if type(index) ~= "number" then return nil end
    return CCAEnums.Elements[index]
end

--- Map a list of AdditionalChoices indices to structured entries with Name and Value
--- @param choices number[]|nil
--- @return table
function CCAEnums.MapAdditionalChoices(choices)
    local result = {}
    if choices == nil then return result end
    for i, value in ipairs(choices) do
        local name = CCAEnums.GetAdditionalChoiceName(i) -- Round to nearest integer for lookup
        table.insert(result, { Name = name, Value = value })
    end
    return result
end

--- Map a list of Elements to structured entries with Name and all element properties
--- @param elements table<string, any>[]|nil
--- @return table
function CCAEnums.MapElements(elements)
    local result = {}
    if elements == nil then return result end
    for i, element in ipairs(elements) do
        local name = CCAEnums.GetElementName(i) -- Use array index for enum lookup
        -- Create a copy of the element adding the Name field
        local mappedElement = {
            Type = name,
        }
        if element then
            for k, v in pairs(element) do
                mappedElement[k] = v
            end
        end
        table.insert(result, mappedElement)
    end
    return result
end

return CCAEnums
