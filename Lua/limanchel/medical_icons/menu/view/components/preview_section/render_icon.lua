---@class RenderIconSource
---@field atlas_path string
---@field x integer
---@field y integer
---@field width integer
---@field height integer

---@class RenderIconOverlay
---@field source RenderIconSource
---@field x integer
---@field y integer
---@field scale number

---@class RenderIconOptions
---@field icon_size integer|nil
---@field display_scale integer|nil

---@class RenderIconLayer
---@field source RenderIconSource
---@field target_x integer
---@field target_y integer
---@field target_width integer
---@field target_height integer

---@class RenderIconModule
---@field RenderIcon fun(parent: Barotrauma.GUIComponent, base: RenderIconSource, overlays: RenderIconOverlay[], options: RenderIconOptions|nil)

local _, LUA_PATH, log = ...

---@type logger.logger
-- C# overlay placement tracing uses the shared menu logger.
local render_log = log

---@type OverlayCalculator
local overlay_calculator =
    assert(loadfile(LUA_PATH .. "/csharp/overlay_calculator/init.lua"))(nil, LUA_PATH, render_log)
overlay_calculator.init()

---@type RenderIconModule
local render_icon = {}

local DEFAULT_ICON_SIZE = 64
local DEFAULT_DISPLAY_SCALE = 1

---@param value number
---@return integer
local function round(value)
    return math.floor(value + 0.5)
end

---@param options RenderIconOptions|nil
---@return integer icon_size
---@return integer display_scale
---Keeps RenderIcon calls compact while making the renderer defaults explicit.
local function normalize_options(options)
    if options == nil then
        return DEFAULT_ICON_SIZE, DEFAULT_DISPLAY_SCALE
    end

    local icon_size = options.icon_size or DEFAULT_ICON_SIZE
    local display_scale = options.display_scale or DEFAULT_DISPLAY_SCALE

    if icon_size <= 0 or display_scale <= 0 then
        error("invalid optional params")
    end

    return icon_size, display_scale
end

---@param content_source_rect OverlayCalculatorRect
---@param source RenderIconSource
---@param scale number
---@return integer source_x
---@return integer source_y
---@return integer source_width
---@return integer source_height
---Maps the clipped scaled overlay placement back into the overlay atlas source rect.
local function get_overlay_source_rect(content_source_rect, source, scale)
    local source_x = math.min(source.width - 1, math.floor(content_source_rect.X / scale))
    local source_y = math.min(source.height - 1, math.floor(content_source_rect.Y / scale))
    local source_width = math.max(1, math.min(source.width - source_x, math.floor(content_source_rect.Width / scale)))
    local source_height =
        math.max(1, math.min(source.height - source_y, math.floor(content_source_rect.Height / scale)))

    return source_x, source_y, source_width, source_height
end

---@param base RenderIconSource
---@param icon_size integer
---@return RenderIconLayer
---Creates the first full-icon layer that every render starts from.
local function create_base_layer(base, icon_size)
    return {
        source = base,
        target_x = 0,
        target_y = 0,
        target_width = icon_size,
        target_height = icon_size,
    }
end

---@param overlay RenderIconOverlay
---@param icon_size integer
---@return RenderIconLayer|nil
---Calculates the clipped target and source rectangles for one overlay.
local function create_overlay_layer(overlay, icon_size)
    if overlay.scale <= 0 then
        return nil
    end

    local content_width = math.max(1, round(overlay.source.width * overlay.scale))
    local content_height = math.max(1, round(overlay.source.height * overlay.scale))

    local placement = overlay_calculator.calculate({
        ContainerSize = {
            X = icon_size,
            Y = icon_size,
        },
        ContentSize = {
            X = content_width,
            Y = content_height,
        },
        DesiredPosition = {
            X = overlay.x,
            Y = overlay.y,
        },
    })
    if placement == nil then
        return nil
    end

    local source_offset_x, source_offset_y, source_width, source_height =
        get_overlay_source_rect(placement.SourceRect, overlay.source, overlay.scale)

    return {
        source = {
            atlas_path = overlay.source.atlas_path,
            x = overlay.source.x + source_offset_x,
            y = overlay.source.y + source_offset_y,
            width = source_width,
            height = source_height,
        },
        target_x = placement.TargetPosition.X,
        target_y = placement.TargetPosition.Y,
        target_width = placement.SourceRect.Width,
        target_height = placement.SourceRect.Height,
    }
end

---@param base RenderIconSource
---@param overlays RenderIconOverlay[]
---@param icon_size integer
---@return RenderIconLayer[]
---Turns source data into draw-ready layers; GUI creation happens later.
local function build_layers(base, overlays, icon_size)
    ---@type RenderIconLayer[]
    local layers = {
        create_base_layer(base, icon_size),
    }

    for _, overlay in ipairs(overlays) do
        local layer = create_overlay_layer(overlay, icon_size)
        if layer ~= nil then
            table.insert(layers, layer)
        end
    end

    return layers
end

---@param parent Barotrauma.GUIComponent
---@param icon_size integer
---@param display_scale integer
---@return Barotrauma.GUIComponent
---Creates the clipped viewport that keeps all layers inside icon bounds.
local function create_viewport(parent, icon_size, display_scale)
    local viewport = GUI.ScissorComponent(
        GUI.RectTransform(
            Point(icon_size * display_scale, icon_size * display_scale),
            parent.RectTransform,
            GUI.Anchor.Center
        )
    )
    viewport.CanBeFocused = false

    return viewport
end

---@param parent Barotrauma.GUIComponent
---@param layer RenderIconLayer
---@param display_scale integer
---Draws one prepared layer into the render viewport.
local function draw_layer(parent, layer, display_scale)
    local sprite = Sprite(
        layer.source.atlas_path,
        Rectangle(layer.source.x, layer.source.y, layer.source.width, layer.source.height),
        Vector2(0.5, 0.5),
        0
    )

    local image = GUI.Image(
        GUI.RectTransform(
            Point(layer.target_width * display_scale, layer.target_height * display_scale),
            parent.RectTransform,
            GUI.Anchor.TopLeft,
            GUI.Pivot.TopLeft
        ),
        sprite,
        true
    )
    image.RectTransform.AbsoluteOffset = Point(layer.target_x * display_scale, layer.target_y * display_scale)
    image.CanBeFocused = false
end

---@param parent Barotrauma.GUIComponent
---@param layers RenderIconLayer[]
---@param display_scale integer
---Applies the already calculated render layers to GUI.Image components.
local function draw_layers(parent, layers, display_scale)
    for _, layer in ipairs(layers) do
        draw_layer(parent, layer, display_scale)
    end
end

---@param parent Barotrauma.GUIComponent
---@param base RenderIconSource
---@param overlays RenderIconOverlay[]
---@param options RenderIconOptions|nil
---Renders a base icon plus overlays into a new clipped GUI child under parent.
function render_icon.RenderIcon(parent, base, overlays, options)
    local icon_size, display_scale = normalize_options(options)
    local layers = build_layers(base, overlays, icon_size)
    local viewport = create_viewport(parent, icon_size, display_scale)

    draw_layers(viewport.Content, layers, display_scale)
end

return render_icon
