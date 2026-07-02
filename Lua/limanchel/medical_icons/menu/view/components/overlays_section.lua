---@class OverlaysSection
---@field bind fun(ui: ui_runtime.Tree, registry: Registry, draft_settings: settings, on_changed: fun()): fun()

---@type OverlaysSection
local overlays_section = {}

---@class OverlayPosition
---@field label string
---@field x number|nil
---@field y number|nil

---@type OverlayPosition[]
-- Preset coordinates are expressed in icon-space. The renderer later clamps
-- right/bottom presets against the final overlay size, so 64 means "edge".
local POSITIONS = {
    { label = "top-left", x = 0, y = 0 },
    { label = "top-right", x = 64, y = 0 },
    { label = "bottom-left", x = 0, y = 64 },
    { label = "bottom-right", x = 64, y = 64 },
    { label = "custom" },
}

local CUSTOM_POSITION_LABEL = "custom"

---@param value number
---@param min_value number
---@param max_value number
---@return number
local function clamp(value, min_value, max_value)
    if value < min_value then
        return min_value
    end
    if value > max_value then
        return max_value
    end
    return value
end

---@param value number
---@param step number
---@return number
local function snap(value, step)
    return math.floor(value / step + 0.5) * step
end

---@param draft_settings settings
---@param overlaypack_name string
---@return integer|nil
local function find_overlaypack_index(draft_settings, overlaypack_name)
    for index, overlaypack in ipairs(draft_settings.overlaypacks) do
        if overlaypack.name == overlaypack_name then
            return index
        end
    end
end

---@param registry Registry
---@param draft_settings settings
---@param current_name string|nil
---@return string[]
local function get_available_overlaypack_names(registry, draft_settings, current_name)
    local names = {}
    for _, overlaypack_name in ipairs(registry.overlaypack_names) do
        if overlaypack_name == current_name or find_overlaypack_index(draft_settings, overlaypack_name) == nil then
            table.insert(names, overlaypack_name)
        end
    end
    return names
end

---@return string[]
local function get_position_labels()
    local labels = {}
    for _, position in ipairs(POSITIONS) do
        table.insert(labels, position.label)
    end
    return labels
end

---@param label string
---@return OverlayPosition|nil
local function get_position_by_label(label)
    for _, position in ipairs(POSITIONS) do
        if position.label == label then
            return position
        end
    end
end

---@param setting overlaypack_setting
---@return string
local function get_position_label(setting)
    for _, position in ipairs(POSITIONS) do
        if position.x ~= nil and position.y ~= nil and setting.x == position.x and setting.y == position.y then
            return position.label
        end
    end
    return CUSTOM_POSITION_LABEL
end

---@param node ui_runtime.Node
---@param value number
---@param min_value number
---@param max_value number
---@param step number
---@param on_value_changed fun(value: number)
local function bind_slider(node, value, min_value, max_value, step, on_value_changed)
    local slider = node:as_slider()
    slider:set_value(clamp(snap(value, step), min_value, max_value))
    slider:on_changed(function(raw_value)
        local next_value = clamp(snap(tonumber(raw_value) or min_value, step), min_value, max_value)
        slider:set_value(next_value)
        on_value_changed(next_value)
    end)
end

---@param registry Registry
---@param draft_settings settings
---@param row ui_runtime.Node
---@param setting overlaypack_setting
---@param setting_index integer
---@param refresh fun()
---@param on_changed fun()
local function bind_overlay_row(registry, draft_settings, row, setting, setting_index, refresh, on_changed)
    local overlay_dropdown = row:get("layout.top.overlay_dropdown"):as_dropdown()
    overlay_dropdown:set_items(get_available_overlaypack_names(registry, draft_settings, setting.name))
    overlay_dropdown:set_selected(setting.name)
    overlay_dropdown:on_selected(function(selected_overlaypack_name)
        local next_name = tostring(selected_overlaypack_name)
        if setting.name ~= next_name and find_overlaypack_index(draft_settings, next_name) == nil then
            draft_settings.overlaypacks[setting_index].name = next_name
            refresh()
            on_changed()
        end
    end)

    local position_dropdown = row:get("layout.top.position_dropdown"):as_dropdown()
    position_dropdown:set_items(get_position_labels())
    position_dropdown:set_selected(get_position_label(setting))

    position_dropdown:on_selected(function(selected_position_label)
        local position = get_position_by_label(tostring(selected_position_label))
        if position ~= nil and position.x ~= nil and position.y ~= nil then
            setting.x = position.x
            setting.y = position.y
            row:get("layout.sliders.x.slider"):as_slider():set_value(setting.x)
            row:get("layout.sliders.y.slider"):as_slider():set_value(setting.y)
            on_changed()
        end
    end)

    row:get("layout.top.remove_button"):as_button():on_click(function()
        table.remove(draft_settings.overlaypacks, setting_index)
        refresh()
        on_changed()
        return true
    end)

    bind_slider(row:get("layout.sliders.scale.slider"), setting.scale, 0, 3, 0.1, function(value)
        setting.scale = value
        on_changed()
    end)

    bind_slider(row:get("layout.sliders.x.slider"), setting.x, 0, 64, 1, function(value)
        setting.x = value
        position_dropdown:set_selected(CUSTOM_POSITION_LABEL)
        on_changed()
    end)

    bind_slider(row:get("layout.sliders.y.slider"), setting.y, 0, 64, 1, function(value)
        setting.y = value
        position_dropdown:set_selected(CUSTOM_POSITION_LABEL)
        on_changed()
    end)
end

---@param ui ui_runtime.Tree
---@param registry Registry
---@param draft_settings settings
---@param on_changed fun()
---@return fun()
function overlays_section.bind(ui, registry, draft_settings, on_changed)
    local count = ui:get(
        "window_content.body.settings_column.overlays_section.overlays_content.overlays_header.overlays_count"
    ):as_text()
    local add_button_node =
        ui:get("window_content.body.settings_column.overlays_section.overlays_content.overlays_header.add_layer_button")
    local add_button = add_button_node:as_button()
    local list = ui:get("window_content.body.settings_column.overlays_section.overlays_content.overlay_list")

    local function refresh()
        list:clear()
        count:set_text(tostring(#draft_settings.overlaypacks) .. " active")

        for index, setting in ipairs(draft_settings.overlaypacks) do
            local row = ui:create("overlay_row", list)
            bind_overlay_row(registry, draft_settings, row, setting, index, refresh, on_changed)
        end

        add_button_node:set_enabled(#get_available_overlaypack_names(registry, draft_settings, nil) > 0)
    end

    add_button:on_click(function()
        local available_names = get_available_overlaypack_names(registry, draft_settings, nil)
        if #available_names > 0 then
            table.insert(draft_settings.overlaypacks, {
                name = available_names[1],
                x = 0,
                y = 0,
                scale = 1,
            })
            refresh()
            on_changed()
        end
        return true
    end)

    refresh()
    return refresh
end

return overlays_section
