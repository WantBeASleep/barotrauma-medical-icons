---@class AtlasComposerInput
---@field input_atlas_path string
---@field operations AtlasComposerOverlayPackOperationSpec[]

---@class AtlasComposerOperationBuilder
---@field build fun(registry: Registry, settings: settings): AtlasComposerInput

---@type AtlasComposerOperationBuilder
local operation_builder = {}

---@param item_atlas item_atlas_item[]
---@return table<string, item_atlas_item>
---Indexes output icon rectangles by item identifier for direct overlay lookup.
local function index_item_atlas(item_atlas)
    local items = {}

    for _, item in ipairs(item_atlas) do
        items[item.item] = item
    end

    return items
end

---@param overlay_atlas overlay_atlas_item[]
---@return table<string, overlay_atlas_item>
---Indexes overlay source rectangles by overlay identifier.
local function index_overlay_atlas(overlay_atlas)
    local overlays = {}

    for _, overlay in ipairs(overlay_atlas) do
        overlays[overlay.overlay] = overlay
    end

    return overlays
end

---@param item item_atlas_item
---@param overlay overlay_atlas_item
---@return AtlasComposerOverlayApplySpec
---Creates one plain Lua DTO spec consumed later by the C# bridge wrapper.
local function create_overlay_apply(item, overlay)
    return {
        OverlayAtlasSourceX = overlay.x,
        OverlayAtlasSourceY = overlay.y,
        OverlayAtlasSourceWidth = overlay.width,
        OverlayAtlasSourceHeight = overlay.height,
        OutputAtlasIconX = item.icon_x,
        OutputAtlasIconY = item.icon_y,
    }
end

---@param texturepack TexturepackAssets
---@param overlaypack OverlaypackAssets
---@param setting overlaypack_setting
---@return AtlasComposerOverlayPackOperationSpec
---Builds the complete operation for one configured overlaypack.
local function create_overlaypack_operation(texturepack, overlaypack, setting)
    local item_by_name = index_item_atlas(texturepack.item_atlas)
    local overlay_by_name = index_overlay_atlas(overlaypack.overlay_atlas)
    local item_overlays = overlaypack.item_overlays[texturepack.name]
    local overlays = {}

    for index, item_overlay in ipairs(item_overlays) do
        overlays[index] = create_overlay_apply(item_by_name[item_overlay.item], overlay_by_name[item_overlay.overlay])
    end

    return {
        OverlayPackAtlasPath = overlaypack.atlas_path,
        OverlayOffsetWithinIconX = setting.x,
        OverlayOffsetWithinIconY = setting.y,
        OverlayScale = setting.scale,
        Overlays = overlays,
    }
end

---@param registry Registry
---@param settings settings
---@return AtlasComposerInput
function operation_builder.build(registry, settings)
    local texturepack = registry.texturepacks[settings.texturepack]
    local operations = {}

    for index, setting in ipairs(settings.overlaypacks) do
        operations[index] = create_overlaypack_operation(texturepack, registry.overlaypacks[setting.name], setting)
    end

    return {
        input_atlas_path = texturepack.icons_path,
        operations = operations,
    }
end

return operation_builder
