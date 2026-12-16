-- Thanks FocusBG3 for sharing the code for updating portraits in SE v31!

---@class IconStatsEntry: StatsObject
---@field RootTemplate string

---@class IconOverrideEntry
---@field Override boolean
---@field Parameter FixedString
---@field Preset boolean?
---@field Value any
---@field field_9 integer?

---@alias IconOverrideEntryList IconOverrideEntry[]
---@alias IconVector3List MaterialVector3ParameterPreset[]

---@class IconRequestData
---@field ArmorSetState string?
---@field Equipment FixedString[]?
---@field Template FixedString?
---@field Trigger string?
---@field Visual FixedString?
---@field VisualSet VisualSetSlots?
---@field field_1B0 integer?

---@class IconColorDefinitionResource: ResourceGuidResource
---@field Color vec4

---@class IconManager
--- Handles rendering and updating character portrait icons after preset application.
---@field System "ClientCharacterIconRender"
---@field VisualSetParams table<string, table>
---@field MaterialsParams table<string, table>
---@field MaterialPresetParams table<string, table>
---@field StatsOverrides table<string, string>
IconManager = {
    System = "ClientCharacterIconRender",
    VisualSetParams = {},
    MaterialsParams = {},
    MaterialPresetParams = {},
    StatsOverrides = {},
}

--- Delay (ms) before submitting an icon render request after preset apply.
--- Allows time for replication to propagate visual changes to the client entity.
local PORTRAIT_RENDER_DELAY_MS = 1000
local RGB_BLUE_INDEX = 3
local LINEAR_RGB_GAMMA = 2.2
local PARAM_TYPE_OVERRIDE_TYPES = {
    Integer = "FloatOverrides",
    Float = "FloatOverrides",
    Float2 = "Vec2Overrides",
    Float3 = "Vec3Overrides",
    Float4 = "Vec4Overrides",
    FixedString = "TextureOverrides", --TODO: Verify
}

---@param rgb vec3|vec4
---@return vec3
function IconManager:sRGBToLinearRGB(rgb)
    --[[
    -- Gamma correction to linear rgb
    for i = 1,3 do
        local c = rgb[i]
        if c <= 0.04045 then
            c = c / 12.92
        else
            c = ((c + 0.055) / 1.055) ^ 2.4
        end
        rgb[i] = c
    end
    --]]
    -- Game uses approximation
    return {
        rgb[1] ^ LINEAR_RGB_GAMMA,
        rgb[2] ^ LINEAR_RGB_GAMMA,
        rgb[RGB_BLUE_INDEX] ^ LINEAR_RGB_GAMMA,
    }
end

function IconManager:RevertColorEdits()
    for templateId, parameters in pairs(self.VisualSetParams) do
        local template = Ext.Template.GetTemplate(templateId) --[[@as ItemTemplate?]]
        if template ~= nil then
            Ext.Types.Unserialize(template.Equipment.VisualSet.MaterialOverrides.Vector3Parameters, parameters)
        end
        self.VisualSetParams[templateId] = nil
    end

    for materialId, parameters in pairs(self.MaterialsParams) do
        local material = Ext.Resource.Get(materialId, "Material") --[[@as ResourceMaterialResource?]]
        if material ~= nil then Ext.Types.Unserialize(material.Instance.Parameters.Vector3Parameters, parameters) end
        self.MaterialsParams[materialId] = nil
    end

    for presetId, parameters in pairs(self.MaterialPresetParams) do
        local preset = Ext.Resource.Get(presetId, "MaterialPreset") --[[@as ResourceMaterialPresetResource?]]
        if preset ~= nil then Ext.Types.Unserialize(preset.Presets.Vector3Parameters, parameters) end
        self.MaterialPresetParams[presetId] = nil
    end

    for stat, originalTemplate in pairs(self.StatsOverrides) do
        local statsEntry = Ext.Stats.Get(stat) --[[@as IconStatsEntry?]]
        if statsEntry ~= nil then
            statsEntry.RootTemplate = originalTemplate
            statsEntry:Sync()
        end
    end
end

-- Does not overwrite parameter values that may already exist in overrides
---@param presetParameters {Color:boolean, Custom:boolean, Enabled:boolean, Parameter:FixedString, Value:any}[]
---@param overrides IconOverrideEntry[]
function IconManager:AddPresetParametersToOverrides(presetParameters, overrides)
    for _, presetOverride in ipairs(presetParameters) do
        local foundParam = false
        for _, override in ipairs(overrides) do
            if override.Parameter == presetOverride.Parameter then
                foundParam = true
                break
            end
        end

        if not foundParam then
            overrides[#overrides + 1] = {
                Override = presetOverride.Enabled,
                Parameter = presetOverride.Parameter,
                Preset = true,
                Value = presetOverride.Value,
                field_9 = 0,
            }
        end
    end
end

---@param presetParameters {Color:boolean, Custom:boolean, Enabled:boolean, Parameter:FixedString, Value:any}[]
---@param overrides IconOverrideEntry[]
function IconManager:AddCCParametersToOverrides(presetParameters, overrides)
    for _, override in ipairs(presetParameters) do
        overrides[#overrides + 1] = {
            Override = override.Enabled,
            Parameter = override.Parameter,
            Preset = true,
            Value = override.Value,
            field_9 = 0,
        }
    end
end

---@param character EntityHandle
---@param item EntityHandle
---@return boolean
function IconManager:ShouldIncludeItemInPortrait(character, item)
    if character.ClientEquipmentVisuals == nil then return false end
    local slot = item.Equipable and item.Equipable.Slot
    if slot then
        local equipmentVisuals = character.ClientEquipmentVisuals.Equipment
        local isLoaded = equipmentVisuals[slot] ~= nil and equipmentVisuals[slot].Loaded
        if isLoaded then
            -- Underwear is always loaded if equipped, being hidden by vertex painting.
            -- TODO: Probably should look through character.Visual for underwear vertexmask.
            if slot == "Underwear" then
                local vanityBodyIsLoaded = equipmentVisuals.VanityBody ~= nil and equipmentVisuals.VanityBody.Loaded
                local chestIsLoaded = equipmentVisuals.Breast ~= nil and equipmentVisuals.Breast.Loaded
                return not vanityBodyIsLoaded and not chestIsLoaded
            else
                return isLoaded
            end
        end
    end

    return false
end

---@param character EntityHandle
---@param request IconRequestData
function IconManager:BuildRequestArmorSetState(character, request)
    local equipment = character.ClientEquipmentVisibilityState ~= nil
        and character.ClientEquipmentVisibilityState.Equipment
    if equipment then
        for slot in pairs(equipment) do
            if tostring(slot):find("^Vanity") then
                request.ArmorSetState = "Vanity"
                return
            end
        end
    end
    request.ArmorSetState = "Normal"
end

---@param res ResourceMaterialPresetResource
---@param overrides MaterialParameterPresetsContainer
function IconManager:AddColorMaterialPresetParameters(res, overrides)
    self:AddPresetParametersToOverrides(res.Presets.ScalarParameters, overrides.FloatOverrides)
    self:AddPresetParametersToOverrides(res.Presets.Texture2DParameters, overrides.TextureOverrides)
    self:AddPresetParametersToOverrides(res.Presets.Vector2Parameters, overrides.Vec2Overrides)
    self:AddPresetParametersToOverrides(res.Presets.Vector3Parameters, overrides.Vec3Overrides)
    self:AddPresetParametersToOverrides(res.Presets.VectorParameters, overrides.Vec4Overrides)
    self:AddPresetParametersToOverrides(res.Presets.VirtualTextureParameters, overrides.VirtualTextureOverrides)
end

---@param characterCharacterCreationAppearance CharacterCreationAppearanceComponent
---@param overrides MaterialParameterPresetsContainer
function IconManager:AddColorPresetsFromCharacterCreation(characterCharacterCreationAppearance, overrides)
    local colorEntries = {
        { guid = characterCharacterCreationAppearance.EyeColor, type = "CharacterCreationEyeColor" },
        { guid = characterCharacterCreationAppearance.SecondEyeColor, type = "CharacterCreationEyeColor" },
        { guid = characterCharacterCreationAppearance.HairColor, type = "CharacterCreationHairColor" },
        { guid = characterCharacterCreationAppearance.SkinColor, type = "CharacterCreationSkinColor" },
    }
    for _, entry in pairs(colorEntries) do
        local color = Ext.StaticData.Get(entry.guid, entry.type) --[[@as ResourceCharacterCreationColor?]]
        if color ~= nil then
            local res = Ext.Resource.Get(color.MaterialPresetUUID, "MaterialPreset") --[[@as ResourceMaterialPresetResource?]]
            if res ~= nil then self:AddColorMaterialPresetParameters(res, overrides) end
        end
    end
end

---@param materialPresets MaterialScalarParameterPreset[]
---@param element CharacterCreationAppearanceMaterialSetting
---@param overrides MaterialParameterFloat[]
local function AppendScalarMaterialOverrides(materialPresets, element, overrides)
    for _, param in ipairs(materialPresets) do
        ---@type number
        local value
        --TODO: Roughness
        if param.Parameter:find("Intensity$") or param.Parameter:find("Color") then
            value = element.ColorIntensity -- TODO: Verify Color
        elseif param.Parameter:find("Metalness$") then
            value = element.MetallicTint
        else
            value = param.Value
        end
        overrides[#overrides + 1] = {
            Override = true,
            Parameter = param.Parameter,
            Preset = true,
            Value = value,
            field_9 = 0,
        }
    end
end

---@param materialPresets MaterialTexture2DParameterPreset[]
---@param overrides MaterialParameterTexture[]
local function AppendTextureMaterialOverrides(materialPresets, overrides)
    for _, param in pairs(materialPresets) do
        overrides[#overrides + 1] = {
            Override = true,
            Parameter = param.Parameter,
            Preset = true,
            Value = param.Value,
            field_9 = 0,
        }
    end
end

---@param materialPresets MaterialVector2ParameterPreset[]
---@param overrides MaterialParameterVec2[]
local function AppendVec2MaterialOverrides(materialPresets, overrides)
    for _, param in pairs(materialPresets) do
        overrides[#overrides + 1] = {
            Override = true,
            Parameter = param.Parameter,
            Preset = true,
            Value = param.Value,
            field_9 = 0,
        }
    end
end

---@param materialPresets MaterialVector3ParameterPreset[]
---@param element CharacterCreationAppearanceMaterialSetting
---@param rgb vec3
---@param overrides MaterialParameterVec3[]
local function AppendVec3MaterialOverrides(materialPresets, element, rgb, overrides)
    for _, param in pairs(materialPresets) do
        ---@type vec3
        local value
        if param.Parameter:find("Intensity$") then
            value = { 0, 0, element.ColorIntensity }
        elseif param.Parameter:find("Color") then
            value = rgb -- TODO: Verify
        else
            value = param.Value
        end
        overrides[#overrides + 1] = {
            Override = true,
            Parameter = param.Parameter,
            Preset = true,
            Value = value,
            field_9 = 0,
        }
    end
end

---@param materialPresets MaterialVectorParameterPreset[]
---@param element CharacterCreationAppearanceMaterialSetting
---@param rgb vec3
---@param overrides MaterialParameterVec4[]
local function AppendVec4MaterialOverrides(materialPresets, element, rgb, overrides)
    for _, param in pairs(materialPresets) do
        ---@type vec4
        local value
        if param.Parameter:find("Intensity$") then
            value = { 0, 0, element.ColorIntensity, 0 }
        elseif param.Parameter:find("Color") then
            value = { rgb[1], rgb[2], rgb[RGB_BLUE_INDEX], 1 } -- TODO: Verify
        else
            value = param.Value
        end
        overrides[#overrides + 1] = {
            Override = true,
            Parameter = param.Parameter,
            Preset = true,
            Value = value,
            field_9 = 0,
        }
    end
end

---@param materialPresets MaterialVirtualTextureParameterPreset[]
---@param overrides MaterialParameterTexture[]
local function AppendVirtualTextureMaterialOverrides(materialPresets, overrides)
    for _, param in pairs(materialPresets) do
        overrides[#overrides + 1] = {
            Override = true,
            Parameter = param.Parameter,
            Preset = true,
            Value = param.Value,
            field_9 = 0,
        }
    end
end

---@param element CharacterCreationAppearanceMaterialSetting
---@param overrides MaterialParameterPresetsContainer
function IconManager:AddElementMaterialOverrides(element, overrides)
    local ccMaterial = Ext.StaticData.Get(element.Material, "CharacterCreationAppearanceMaterial") --[[@as ResourceCharacterCreationAppearanceMaterial?]]
    if ccMaterial == nil then return end
    local materialPreset = Ext.Resource.Get(ccMaterial.MaterialPresetUUID, "MaterialPreset") --[[@as ResourceMaterialPresetResource?]]
    if materialPreset == nil then return end

    local materialPresets = materialPreset.Presets
    local colorDefinition = Ext.StaticData.Get(element.Color, "ColorDefinition") --[[@as IconColorDefinitionResource?]]
    ---@type vec3
    local rgb
    if colorDefinition ~= nil then
        rgb = self:sRGBToLinearRGB(colorDefinition.Color)
    else
        rgb = { 0, 0, 0 }
    end

    if ccMaterial.MaterialTypeName == "Tattoo" then
        overrides.Vec3Overrides[#overrides.Vec3Overrides + 1] = {
            Override = true,
            Parameter = "TattooColorB",
            Preset = true,
            field_9 = 0,
            Value = rgb,
        }
    end

    AppendScalarMaterialOverrides(materialPresets.ScalarParameters, element, overrides.FloatOverrides)
    AppendTextureMaterialOverrides(materialPresets.Texture2DParameters, overrides.TextureOverrides)
    AppendVec2MaterialOverrides(materialPresets.Vector2Parameters, overrides.Vec2Overrides)
    AppendVec3MaterialOverrides(materialPresets.Vector3Parameters, element, rgb, overrides.Vec3Overrides)
    AppendVec4MaterialOverrides(materialPresets.VectorParameters, element, rgb, overrides.Vec4Overrides)
    AppendVirtualTextureMaterialOverrides(materialPresets.VirtualTextureParameters, overrides.VirtualTextureOverrides)
end

-- Adds character creation information to override tables within overrides
---@param character EntityHandle
---@param overrides MaterialParameterPresetsContainer
function IconManager:BuildRequestOverridesFromCharacterCreation(character, overrides)
    local appearance = character.CharacterCreationAppearance
    if appearance == nil then return end

    self:AddColorPresetsFromCharacterCreation(appearance, overrides)

    -- Add selectable CC option information
    for _, element in pairs(appearance.Elements) do
        self:AddElementMaterialOverrides(element, overrides)
    end
end

---@param overrideType string
---@param overrides MaterialParameterPresetsContainer
---@return IconOverrideEntryList|nil
local function GetOverrideGroup(overrideType, overrides)
    if overrideType == "FloatOverrides" then
        return overrides.FloatOverrides --[[@as IconOverrideEntryList]]
    end
    if overrideType == "Vec2Overrides" then
        return overrides.Vec2Overrides --[[@as IconOverrideEntryList]]
    end
    if overrideType == "Vec3Overrides" then
        return overrides.Vec3Overrides --[[@as IconOverrideEntryList]]
    end
    if overrideType == "Vec4Overrides" then
        return overrides.Vec4Overrides --[[@as IconOverrideEntryList]]
    end
    if overrideType == "TextureOverrides" then
        return overrides.TextureOverrides --[[@as IconOverrideEntryList]]
    end
    return nil
end

---@param scriptParameter ResourceScriptMaterialParameterOverride
---@param overrides MaterialParameterPresetsContainer
local function ApplyScriptParameterOverride(scriptParameter, overrides)
    local paramType = scriptParameter.ParameterType
    if paramType == "" then return end
    local overrideType = PARAM_TYPE_OVERRIDE_TYPES[paramType]
    if overrideType == nil then return end
    local overrideGroup = GetOverrideGroup(overrideType, overrides)
    if overrideGroup == nil then return end

    local foundParam = false
    for _, override in ipairs(overrideGroup) do
        if override.Parameter == scriptParameter.ParameterName then
            override.Value = scriptParameter.ParameterValue
            foundParam = true
            break
        end
    end

    if not foundParam then
        overrideGroup[#overrideGroup + 1] = {
            Override = true,
            Parameter = scriptParameter.ParameterName,
            Preset = true,
            Value = scriptParameter.ParameterValue,
            field_9 = 0,
        }
    end
end

---@param presetOverride ResourceScriptMaterialPresetOverride
---@param overrides MaterialParameterPresetsContainer
local function ApplyScriptPresetOverride(presetOverride, overrides)
    for _, parameterGuid in pairs(presetOverride.ParameterUuids) do
        local scriptParameter = Ext.StaticData.Get(parameterGuid, "ScriptMaterialParameterOverride") --[[@as ResourceScriptMaterialParameterOverride?]]
        if scriptParameter ~= nil then ApplyScriptParameterOverride(scriptParameter, overrides) end
    end
end

-- Script overrides, e.g. selune shart, ersatz eye, illithid
---@param character EntityHandle
---@param overrides MaterialParameterPresetsContainer
function IconManager:AddRequestOverridesFromScriptMaterialOverrides(character, overrides)
    local scriptOverrides = character.MaterialParameterOverride
    if scriptOverrides == nil then return end

    -- TODO: Move this somewhere sensible
    for _, guid in pairs(scriptOverrides.field_0) do
        local presetOverride = Ext.StaticData.Get(guid, "ScriptMaterialPresetOverride") --[[@as ResourceScriptMaterialPresetOverride?]]
        if presetOverride ~= nil then ApplyScriptPresetOverride(presetOverride, overrides) end
    end
end

---@param character EntityHandle
---@param equipmentVisual EclEquipmentVisualSlot
---@param item EntityHandle
---@return MaterialVector3ParameterPreset[]
local function BuildColorParameters(character, equipmentVisual, item)
    ---@type IconVector3List
    local colorParameters = {}
    if item.ItemDye ~= nil then
        local dyeResource = Ext.Resource.Get(item.ItemDye.Color, "MaterialPreset") --[[@as ResourceMaterialPresetResource?]]
        if dyeResource ~= nil then
            colorParameters = Ext.Types.Serialize(dyeResource.Presets.Vector3Parameters) --[[@as IconVector3List]]
        end
    end

    local visualParameters = Ext.Types.Serialize(equipmentVisual.VisualData.Vector3Parameters) --[[@as IconVector3List]]
    for _, visualParam in ipairs(visualParameters) do
        local matchedParam = false
        for j, colorParam in ipairs(colorParameters) do
            if visualParam.Parameter == colorParam.Parameter then
                colorParameters[j] = visualParam
                matchedParam = true
                break
            end
        end

        if not matchedParam then colorParameters[#colorParameters + 1] = visualParam end
    end
    return colorParameters
end

---@param presetResource ResourceMaterialPresetResource
---@param colorParameters MaterialVector3ParameterPreset[]
local function ApplyResourceColorParameters(presetResource, colorParameters)
    for _, presetParam in ipairs(presetResource.Presets.Vector3Parameters) do
        for _, colorParam in ipairs(colorParameters) do
            if presetParam.Parameter == colorParam.Parameter then
                presetParam.Value = colorParam.Value
                break
            end
        end
    end
end

---@param preset ResourcePresetDataMapped
---@param colorParameters MaterialVector3ParameterPreset[]
local function ApplyMaterialPresetOverride(preset, colorParameters)
    if preset.MaterialPresetResource == "00000000-0000-0000-0000-000000000000" then return end
    if IconManager.MaterialPresetParams[preset.MaterialPresetResource] then return end
    local presetResource = Ext.Resource.Get(preset.MaterialPresetResource, "MaterialPreset") --[[@as ResourceMaterialPresetResource?]]
    if presetResource == nil then return end
    local presetParams = Ext.Types.Serialize(presetResource.Presets.Vector3Parameters) --[[@as IconVector3List]]
    IconManager.MaterialPresetParams[preset.MaterialPresetResource] = presetParams
    ApplyResourceColorParameters(presetResource, colorParameters)
end

---@param materialPresets table<FixedString, ResourcePresetDataMapped>
---@param colorParameters MaterialVector3ParameterPreset[]
local function ApplyMaterialPresetOverrides(materialPresets, colorParameters)
    for _, preset in pairs(materialPresets) do
        ApplyMaterialPresetOverride(preset, colorParameters)
    end
end

---@param template ItemTemplate
---@param colorParameters MaterialVector3ParameterPreset[]
local function ApplyVisualSetOverrides(template, colorParameters)
    local equipment = template.Equipment
    if equipment == nil or equipment.VisualSet == nil then return end
    local visualSet = equipment.VisualSet
    if IconManager.VisualSetParams[template.Id] then return end

    local materialOverrides = visualSet.MaterialOverrides
    local overrideParams = Ext.Types.Serialize(materialOverrides.Vector3Parameters) --[[@as IconVector3List]]
    IconManager.VisualSetParams[template.Id] = overrideParams

    ---@type IconVector3List
    local newOverrideParams = {}
    for _, setParam in ipairs(overrideParams) do
        local matchedParam = false
        for _, colorParam in ipairs(colorParameters) do
            if setParam.Parameter == colorParam.Parameter then
                newOverrideParams[#newOverrideParams + 1] = {
                    Value = colorParam.Value,
                    Custom = colorParam.Custom,
                    Enabled = setParam.Enabled,
                    Color = colorParam.Color,
                    Parameter = colorParam.Parameter,
                }
                matchedParam = true
                break
            end
        end

        if not matchedParam then newOverrideParams[#newOverrideParams + 1] = setParam end
    end

    Ext.Types.Unserialize(materialOverrides.Vector3Parameters, newOverrideParams)
    ApplyMaterialPresetOverrides(materialOverrides.MaterialPresets, colorParameters)
end

---@param template ItemTemplate
---@param originalTemplateId FixedString
function IconManager:ApplyTemplateStatsFix(template, originalTemplateId)
    -- Fix templates that don't recurse on their visuals via stats
    local statsEntry = Ext.Stats.Get(template.Stats) --[[@as IconStatsEntry?]]
    if statsEntry == nil then return end
    if statsEntry.RootTemplate ~= "" and statsEntry.RootTemplate ~= originalTemplateId then
        self.StatsOverrides[template.Stats] = statsEntry.RootTemplate
        statsEntry.RootTemplate = originalTemplateId
        statsEntry:Sync()
    end
end

---@param character EntityHandle
---@param item EntityHandle
---@param template ItemTemplate
function IconManager:AppendItemColorOverrides(character, item, template)
    local equipable = item.Equipable
    local visualsComponent = character.ClientEquipmentVisuals
    if equipable == nil or visualsComponent == nil then return end
    local equipmentVisual = visualsComponent.Equipment[equipable.Slot]
    if equipmentVisual == nil or equipmentVisual.VisualData == nil then return end

    local colorParameters = BuildColorParameters(character, equipmentVisual, item)
    ApplyVisualSetOverrides(template, colorParameters)
end

---@param character EntityHandle
---@param item EntityHandle
---@param equipment FixedString[]
function IconManager:AppendEquipmentItem(character, item, equipment)
    local originalTemplateComp = item.OriginalTemplate
    local originalTemplateId = nil
    if originalTemplateComp ~= nil and originalTemplateComp.OriginalTemplate ~= "" then
        originalTemplateId = originalTemplateComp.OriginalTemplate
    end
    local template = nil
    if originalTemplateId ~= nil then
        template = Ext.Template.GetTemplate(originalTemplateId) --[[@as ItemTemplate?]]
    end

    if template ~= nil then
        local templateId = originalTemplateId
        if templateId ~= nil then
            self:ApplyTemplateStatsFix(template, templateId)
            equipment[#equipment + 1] = template.Name
            equipment[#equipment + 1] = template.Stats
            self:AppendItemColorOverrides(character, item, template)
            return
        end
    end

    equipment[#equipment + 1] = item.Data.StatsId
end

---@param character EntityHandle
---@param request IconRequestData
function IconManager:BuildRequestEquipment(character, request)
    local equipment = {}
    local equippedItems = character.InventoryOwner.Inventories[#character.InventoryOwner.Inventories]

    for _, itemEntry in pairs(equippedItems.InventoryContainer.Items) do
        local item = itemEntry.Item
        if self:ShouldIncludeItemInPortrait(character, item) then
            self:AppendEquipmentItem(character, item, equipment)
        end
    end

    request.Equipment = equipment
end

---@param character EntityHandle
---@param request IconRequestData
function IconManager:BuildRequestTemplate(character, request)
    request.Template = character.ClientCharacter.OriginalTemplate.Id
end

---@param character EntityHandle
---@param request IconRequestData
function IconManager:BuildRequestTrigger(character, request)
    request.Trigger = character.ClientCharacter.OriginalTemplate.GeneratePortrait
end

---@param character EntityHandle
---@param request IconRequestData
function IconManager:BuildRequestVisual(character, request)
    local characterVisual =
        Ext.Resource.Get(character.ClientCharacter.OriginalTemplate.CharacterVisualResourceID, "CharacterVisual") --[[@as ResourceCharacterVisualResource]]
    request.Visual = characterVisual.BaseVisual
end

---@param character EntityHandle
---@param overrides MaterialParameterPresetsContainer
function IconManager:BuildRequestVisualSetOverrides(character, overrides)
    local characterVisualResource =
        Ext.Resource.Get(character.ClientCharacter.OriginalTemplate.CharacterVisualResourceID, "CharacterVisual") --[[@as ResourceCharacterVisualResource]]
    local visualSetInfo = characterVisualResource.VisualSet

    self:AddPresetParametersToOverrides(visualSetInfo.MaterialOverrides.ScalarParameters, overrides.FloatOverrides)
    self:AddPresetParametersToOverrides(visualSetInfo.MaterialOverrides.Texture2DParameters, overrides.TextureOverrides)
    self:AddPresetParametersToOverrides(visualSetInfo.MaterialOverrides.Vector2Parameters, overrides.Vec2Overrides)
    self:AddPresetParametersToOverrides(visualSetInfo.MaterialOverrides.Vector3Parameters, overrides.Vec3Overrides)
    self:AddPresetParametersToOverrides(visualSetInfo.MaterialOverrides.VectorParameters, overrides.Vec4Overrides)
    self:AddPresetParametersToOverrides(
        visualSetInfo.MaterialOverrides.VirtualTextureParameters,
        overrides.VirtualTextureOverrides
    )
end

---@param character EntityHandle
---@param request IconRequestData
function IconManager:BuildRequestVisualSet(character, request)
    local characterVisualResource =
        Ext.Resource.Get(character.ClientCharacter.OriginalTemplate.CharacterVisualResourceID, "CharacterVisual") --[[@as ResourceCharacterVisualResource]]
    local visualSetInfo = characterVisualResource.VisualSet
    ---@type VisualSetSlots
    local visualSet = {
        BodySetVisual = visualSetInfo.BodySetVisual,
        LocatorAttachments = {},
        MaterialOverrides = {},
        MaterialParameters = {
            FloatOverrides = {},
            TextureOverrides = {},
            Vec2Overrides = {},
            Vec3Overrides = {},
            Vec4Overrides = {},
            VirtualTextureOverrides = {},
            Presets = {},
            field_60 = "",
        },
        MaterialRemaps = {},
        Materials = {},
        ShowEquipmentVisuals = visualSetInfo.ShowEquipmentVisuals,
        VisualSet = "",
        VisualSlots = {},
    }

    self:BuildRequestOverridesFromCharacterCreation(character, visualSet.MaterialParameters)

    for i, attachment in ipairs(visualSetInfo.LocatorAttachments) do
        visualSet.LocatorAttachments[i] = {
            LocatorName = attachment.LocatorId,
            DisplayName = attachment.VisualResource,
        }
    end

    for k, v in pairs(visualSetInfo.RealMaterialOverrides) do
        visualSet.MaterialOverrides[k] = v
    end

    for k, preset in pairs(visualSetInfo.MaterialOverrides.MaterialPresets) do
        visualSet.MaterialParameters.Presets[k] = {
            CCPreset = preset.MaterialPresetResource,
            GroupName = preset.GroupName,
            field_8 = 0,
        }
    end

    self:BuildRequestVisualSetOverrides(character, visualSet.MaterialParameters)

    for k, v in pairs(visualSetInfo.MaterialRemaps) do
        visualSet.MaterialRemaps[k] = v
    end

    -- Scrape slot information from cloth visual attachments
    for _, attachment in ipairs(character.ClientCharacter.ClothVisual.Attachments) do
        if attachment.Flags & Ext.Enums.VisualAttachmentFlags.VisualSet ~= 0 then
            local visResource = attachment.Visual.VisualResource
            if visResource.Slot ~= "NakedBody" then
                visualSet.VisualSlots[#visualSet.VisualSlots + 1] = {
                    Slot = visResource.Slot,
                    Visual = visResource.Guid,
                    field_8 = visResource.AttachBone,
                }
            end
        end
    end

    self:AddRequestOverridesFromScriptMaterialOverrides(character, visualSet.MaterialParameters)

    request.VisualSet = visualSet
end

---@param character EntityHandle
---@return IconRequestData|nil
function IconManager:BuildRequestForCharacter(character)
    local request = {}
    self:BuildRequestArmorSetState(character, request)
    self:BuildRequestEquipment(character, request)
    self:BuildRequestTemplate(character, request)
    self:BuildRequestTrigger(character, request)
    self:BuildRequestVisual(character, request)
    self:BuildRequestVisualSet(character, request)
    request.field_1B0 = 1

    return request
end

---@param request IconRequestData Should have EclCharacterIconRequestComponent properties
function IconManager:SubmitRequest(request)
    local sys = Ext.System.ClientCharacterIconRender
    sys.SessionCount = sys.SessionCount + 1
    local reqEntity = Ext.Entity.Create()
    local comp = reqEntity:CreateComponent("ClientCharacterIconRequest") --[[@as table<string, any>]]
    local requestEntries = request --[[@as table<string, any>]]
    for k, v in pairs(requestEntries) do
        comp[k] = v
    end
end

---@param entity EntityHandle
---@param icon ScratchBuffer webp binary
function IconManager:SetIcon(entity, icon)
    local customIconComp = entity.CustomIcon or entity:CreateComponent("CustomIcon") --[[@as CustomIconComponent]]
    customIconComp.Icon = icon
    customIconComp.Source = 0
    entity:Replicate("CustomIcon")

    local iconComp = entity.Icon or entity:CreateComponent("Icon") --[[@as IconComponent]]
    iconComp.Icon = "CustomIconSet"
    entity:Replicate("Icon")
end

--- Request a portrait update for a character entity.
--- Builds an icon render request, submits it, and sends the result to the server.
---@param characterUuid string UUID of the character to update
function IconManager:RequestPortraitUpdate(characterUuid)
    local targetEntity = Ext.Entity.Get(characterUuid)
    if targetEntity == nil then
        CPFWarn(0, "IconManager: Could not find entity for portrait update: %s", characterUuid)
        return
    end

    CPFPrint(1, "IconManager: Requesting portrait update for %s", characterUuid)

    Ext.Timer.WaitFor(PORTRAIT_RENDER_DELAY_MS, function()
        -- pcall expects errors from native entity/component access while building the request.
        local success, err = pcall(function()
            local request = self:BuildRequestForCharacter(targetEntity)
            if request == nil then
                CPFWarn(0, "IconManager: Failed to build icon request")
                return
            end

            self:SubmitRequest(request)
        end)

        if not success then CPFWarn(0, "IconManager: Error during portrait update: %s", err) end
    end)
end

-- Auto-revert color edits after icon render completes (registered once at module scope).
Ext.Entity.OnCreateDeferred("ClientCharacterIconResult", function()
    IconManager:RevertColorEdits()
end)

return IconManager
