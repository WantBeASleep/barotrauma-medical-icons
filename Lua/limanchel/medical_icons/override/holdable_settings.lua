---@class OverrideHoldableState
---@field atlas_by_item table<string, item_atlas_item>
---@field texturepack_config TexturepackConfig|nil

---@class OverrideHoldableSettings
---@field set_state fun(state: OverrideHoldableState)
---@field register_item_created_hook fun()
---@field apply_to_item fun(item: Barotrauma.Item)

local _, _, log = ...

local HOOK_EVENT = "item.created"
local HOOK_NAME = "medical_icons.override.holdable_settings"

---@type OverrideHoldableState
local active_state = {
    atlas_by_item = {},
    texturepack_config = nil,
}

---@type boolean
local hook_registered = false

---@type OverrideHoldableSettings
local holdable_settings = {}

---@param item Barotrauma.Item
---@return string
---Reads the prefab identifier from a concrete item instance.
local function get_item_identifier(item)
    if item == nil then
        error("item is required")
    end
    if item.Prefab == nil then
        error("item prefab is required")
    end

    local identifier = item.Prefab.Identifier.Value
    if identifier == nil or identifier == "" then
        error("item prefab identifier is required")
    end

    return identifier
end

---@param atlas_item item_atlas_item
---@return HoldableData|nil
---Finds texture-level holdable settings for the atlas item's source texture.
local function find_holdable_data(atlas_item)
    if active_state.texturepack_config == nil then
        return nil
    end

    local texture_data = active_state.texturepack_config.textures[atlas_item.texture]
    if texture_data == nil then
        return nil
    end

    return texture_data.holdable
end

---@param holdable Barotrauma.Items.Components.Holdable
---@param holdable_data HoldableData
---@return nil
---Applies only fields explicitly declared by the texturepack config.
local function apply_holdable_data(holdable, holdable_data)
    if holdable_data.hold_angle ~= nil then
        holdable.HoldAngle = holdable_data.hold_angle
    end

    if holdable_data.handle1 ~= nil then
        holdable.Handle1 = holdable_data.handle1
    end

    if holdable_data.handle2 ~= nil then
        holdable.Handle2 = holdable_data.handle2
    end
end

---@param state OverrideHoldableState
---@return nil
---Stores the current atlas/config pair used by the item.created hook.
function holdable_settings.set_state(state)
    if state == nil then
        error("holdable state is required")
    end
    if state.atlas_by_item == nil then
        error("holdable state atlas_by_item is required")
    end

    active_state = state
end

---@param item Barotrauma.Item
---@return nil
---Applies configured holdable settings to one live item when the selected texture has them.
function holdable_settings.apply_to_item(item)
    local identifier = get_item_identifier(item)
    local atlas_item = active_state.atlas_by_item[identifier]
    if atlas_item == nil then
        return
    end

    local holdable_data = find_holdable_data(atlas_item)
    if holdable_data == nil then
        return
    end

    local holdable = Game.GetHoldableComponent(item)
    if holdable == nil then
        error(string.format("item '%s' does not have holdable component", identifier))
    end

    apply_holdable_data(holdable, holdable_data)
end

---@return nil
---Registers one stable hook that always reads the latest applied override state.
function holdable_settings.register_item_created_hook()
    if hook_registered then
        return
    end

    Hook.Add(HOOK_EVENT, HOOK_NAME, function(item)
        ---@cast item Barotrauma.Item
        local ok, err = pcall(holdable_settings.apply_to_item, item)
        if not ok and log ~= nil and log.warn ~= nil then
            log:warn(string.format("hook item.created: apply holdable settings to item: %s", tostring(err)))
        end

        return item
    end)

    hook_registered = true
end

return holdable_settings
