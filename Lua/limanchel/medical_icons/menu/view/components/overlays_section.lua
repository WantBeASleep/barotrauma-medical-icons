---@class OverlaysSection
---@field bind fun(ui: ui_runtime.Tree, registry: Registry, draft_settings: settings, on_changed: fun()): fun()

---@type OverlaysSection
local overlays_section = {}

---@class OverlayPosition
---@field x integer
---@field y integer

---@type string[]
local POSITION_LABELS = { "top-left", "top-right", "bottom-left", "bottom-right", "custom" }
local CUSTOM_POSITION_LABEL = "custom"

---@type table<string, OverlayPosition>
-- Preset coordinates are expressed in icon-space. The renderer later clamps
-- right/bottom presets against the final overlay size, so 64 means "edge".
local POSITIONS_BY_LABEL = {
    ["top-left"] = { x = 0, y = 0 },
    ["top-right"] = { x = 64, y = 0 },
    ["bottom-left"] = { x = 0, y = 64 },
    ["bottom-right"] = { x = 64, y = 64 },
}

---@param value any
---@return integer
---Converts slider values to icon-space integer coordinates before they reach settings or C# DTOs.
local function to_integer_coordinate(value)
    return math.floor((tonumber(value) or 0) + 0.5)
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
---@return string[]
local function get_available_overlaypack_names(registry, draft_settings)
    local names = {}
    for _, overlaypack_name in ipairs(registry.overlaypack_names) do
        if find_overlaypack_index(draft_settings, overlaypack_name) == nil then
            table.insert(names, overlaypack_name)
        end
    end
    return names
end

---@param setting overlaypack_setting
---@return string
local function get_position_label(setting)
    for _, label in ipairs(POSITION_LABELS) do
        local position = POSITIONS_BY_LABEL[label]
        if position ~= nil and setting.x == position.x and setting.y == position.y then
            return label
        end
    end
    return CUSTOM_POSITION_LABEL
end

---@param draft_settings settings
---@param setting_index integer
---@param row ui_runtime.Node
---@param position_dropdown ui_runtime.Node
---@param on_changed fun()
local function bind_overlay_row_sliders(draft_settings, setting_index, row, position_dropdown, on_changed)
    local scale_slider = row:get("layout.sliders.scale.slider")
    scale_slider:as_slider():set_value(draft_settings.overlaypacks[setting_index].scale)
    scale_slider:as_slider():on_changed(function(raw_value)
        draft_settings.overlaypacks[setting_index].scale = tonumber(raw_value) or 0
        on_changed()
    end)

    local x_slider = row:get("layout.sliders.x.slider")
    x_slider:as_slider():set_value(draft_settings.overlaypacks[setting_index].x)
    x_slider:as_slider():on_changed(function(raw_value)
        draft_settings.overlaypacks[setting_index].x = to_integer_coordinate(raw_value)
        position_dropdown:as_dropdown():set_selected(CUSTOM_POSITION_LABEL)
        on_changed()
    end)

    local y_slider = row:get("layout.sliders.y.slider")
    y_slider:as_slider():set_value(draft_settings.overlaypacks[setting_index].y)
    y_slider:as_slider():on_changed(function(raw_value)
        draft_settings.overlaypacks[setting_index].y = to_integer_coordinate(raw_value)
        position_dropdown:as_dropdown():set_selected(CUSTOM_POSITION_LABEL)
        on_changed()
    end)
end

---@param registry Registry
---@param draft_settings settings
---@param setting_index integer
---@param row ui_runtime.Node
---@param refresh fun()
---@param on_changed fun()
local function bind_overlay_row(registry, draft_settings, setting_index, row, refresh, on_changed)
    local overlay_dropdown = row:get("layout.top.overlay_dropdown")

    local overlaypack_names = { draft_settings.overlaypacks[setting_index].name }
    for _, overlaypack_name in ipairs(get_available_overlaypack_names(registry, draft_settings)) do
        table.insert(overlaypack_names, overlaypack_name)
    end
    overlay_dropdown:as_dropdown():set_items(overlaypack_names)
    overlay_dropdown:as_dropdown():set_selected(draft_settings.overlaypacks[setting_index].name)

    overlay_dropdown:as_dropdown():on_selected(function(selected_overlaypack_name)
        local next_name = tostring(selected_overlaypack_name)
        if
            draft_settings.overlaypacks[setting_index].name ~= next_name
            and find_overlaypack_index(draft_settings, next_name) == nil
        then
            draft_settings.overlaypacks[setting_index].name = next_name
            refresh()
            on_changed()
        end
    end)

    local position_dropdown = row:get("layout.top.position_dropdown")
    position_dropdown:as_dropdown():set_items(POSITION_LABELS)
    position_dropdown:as_dropdown():set_selected(get_position_label(draft_settings.overlaypacks[setting_index]))

    position_dropdown:as_dropdown():on_selected(function(selected_position_label)
        -- if custom, then position = nil
        local position = POSITIONS_BY_LABEL[tostring(selected_position_label)]
        if position ~= nil then
            draft_settings.overlaypacks[setting_index].x = position.x
            draft_settings.overlaypacks[setting_index].y = position.y
            row:get("layout.sliders.x.slider"):as_slider():set_value(draft_settings.overlaypacks[setting_index].x)
            row:get("layout.sliders.y.slider"):as_slider():set_value(draft_settings.overlaypacks[setting_index].y)
            on_changed()
        end
    end)

    row:get("layout.top.remove_button"):as_button():on_click(function()
        table.remove(draft_settings.overlaypacks, setting_index)
        refresh()
        on_changed()
        return true
    end)

    bind_overlay_row_sliders(draft_settings, setting_index, row, position_dropdown, on_changed)
end

---@param ui ui_runtime.Tree
---@param registry Registry
---@param draft_settings settings
---@param on_changed fun()
---@return fun()
function overlays_section.bind(ui, registry, draft_settings, on_changed)
    local count =
        ui:get("window_content.body.settings_column.overlays_section.overlays_content.overlays_header.overlays_count")
    local add_button =
        ui:get("window_content.body.settings_column.overlays_section.overlays_content.overlays_header.add_layer_button")
    local list = ui:get("window_content.body.settings_column.overlays_section.overlays_content.overlay_list")

    local function refresh()
        list:clear()
        count:as_text():set_text(tostring(#draft_settings.overlaypacks) .. " active")

        for index in ipairs(draft_settings.overlaypacks) do
            local row = ui:create("overlay_row", list)
            bind_overlay_row(registry, draft_settings, index, row, refresh, on_changed)
        end

        add_button:set_enabled(#get_available_overlaypack_names(registry, draft_settings) > 0)
    end

    add_button:as_button():on_click(function()
        local available_names = get_available_overlaypack_names(registry, draft_settings)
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
