---@class DependencyScanner
DependencyScanner = {}
---@type ResourceHelper
local ResourceHelper = Ext.Require("Shared/Helpers/ResourceHelper.lua")

---@class DependencyResource
---@field DisplayName string
---@field ResourceUUID string
---@field SlotName string

---@class ModDependencyInfo
---@field ModName string
---@field Resources DependencyResource[]

---@alias ModDependency table<string, ModDependencyInfo>

-- nil means unbuilt; a completed scan can legitimately find no modded resources.
---@type table<string, string>|nil
local resourceToModMap
---@type table<string, string>|nil
local modUUIDToNameMap

---@param resourceOwners table<string, string>
---@param modUUID Guid
local function addModResources(resourceOwners, modUUID)
    for _, resourceType in ipairs(ResourceHelper.ResourceTypes) do
        ---@cast resourceType ExtResourceManagerType
        local resources = Ext.StaticData.GetByModId(resourceType, modUUID)
        if resources then
            for _, resourceUUID in pairs(resources) do
                resourceOwners[resourceUUID] = modUUID
            end
        end
    end
end

--- Builds the reverse lookup map for resources to mods
---@return table<string, string> resourceOwners
---@return table<string, string> modNames
function DependencyScanner:_BuildReverseLookup()
    ---@type table<string, string>
    local resourceOwners = {}
    ---@type table<string, string>
    local modNames = {}
    local modManager = Ext.Mod.GetModManager()

    for _, mod in pairs(modManager.AvailableMods) do
        if ModValidation:IsModRelevant(mod) then
            local modUUID = mod.Info.ModuleUUID
            modNames[modUUID] = mod.Info.Name
            addModResources(resourceOwners, modUUID)
        end
    end

    return resourceOwners, modNames
end

--- Gets details for a specific resource
---@param resourceUUID string
---@return string displayName, string slotName
function DependencyScanner:GetResourceDetails(resourceUUID)
    return ResourceHelper:GetResourceDetails(resourceUUID)
end

--- Scans a character's appearance data for mod dependencies
---@param ccaData CharacterCreationAppearance
---@return ModDependency[]
function DependencyScanner:GetDependencies(ccaData)
    ---@type table<string, DependencyResource[]>
    local dependencies = {} -- Map<ModUUID, DependencyResource[]>

    local function checkResource(uuid)
        if not uuid or uuid == "" or uuid == Constants.NULL_UUID then return end

        -- Publish both maps only after the full scan succeeds so a failed scan can retry.
        if not resourceToModMap or not modUUIDToNameMap then
            resourceToModMap, modUUIDToNameMap = self:_BuildReverseLookup()
        end

        local modUUID = resourceToModMap and resourceToModMap[uuid]
        if not modUUID then return end

        local resources = dependencies[modUUID]
        if not resources then
            resources = {}
            dependencies[modUUID] = resources
        end

        -- Avoid duplicates
        for _, res in ipairs(resources) do
            if res.ResourceUUID == uuid then return end
        end

        local name, slot = self:GetResourceDetails(uuid)
        table.insert(resources, {
            DisplayName = name,
            ResourceUUID = uuid,
            SlotName = slot,
        })
    end

    -- Scan Visuals
    if ccaData.Visuals then
        for _, visualUUID in ipairs(ccaData.Visuals) do
            checkResource(visualUUID)
        end
    end

    -- Scan Elements (Materials and Colors)
    if ccaData.Elements then
        for _, element in ipairs(ccaData.Elements) do
            checkResource(element.Material)
            checkResource(element.Color)
        end
    end

    -- Scan other fields
    checkResource(ccaData.EyeColor)
    checkResource(ccaData.HairColor)
    checkResource(ccaData.SecondEyeColor)
    checkResource(ccaData.SkinColor)

    -- Convert map to array with new structure
    ---@type ModDependency[]
    local result = {}
    local modNames = modUUIDToNameMap or {}
    for modUUID, resources in pairs(dependencies) do
        local modName = modNames[modUUID] or "Unknown"
        ---@type ModDependency
        local entry = {}
        entry[modUUID] = {
            ModName = modName,
            Resources = resources,
        }
        table.insert(result, entry)
    end

    return result
end

return DependencyScanner
