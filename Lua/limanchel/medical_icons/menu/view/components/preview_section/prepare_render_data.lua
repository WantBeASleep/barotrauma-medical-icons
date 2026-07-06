---@class PreviewRenderData
---@field item string
---@field base RenderIconSource
---@field overlays RenderIconOverlay[]

---@class PreviewRenderDataModule
---@field BuildRenderData fun(registry: Registry, draft_settings: settings, item_name: string): PreviewRenderData|nil

---@type PreviewRenderDataModule
local prepare_render_data = {}

---@param texturepack TexturepackAssets
---@param item_name string
---@return item_atlas_item|nil
---Finds the base icon entry for one item in the active texturepack atlas.
local function find_item(texturepack, item_name)
    for _, item in ipairs(texturepack.item_atlas) do
        if item.item == item_name then
            return item
        end
    end
end

---@param overlaypack OverlaypackAssets
---@param texturepack_name string
---@param item_name string
---@return string|nil
---Resolves which overlay image, if any, applies to this texturepack item.
local function find_item_overlay_name(overlaypack, texturepack_name, item_name)
    local item_overlays = overlaypack.item_overlays[texturepack_name]
    if item_overlays == nil then
        return nil
    end

    for _, item_overlay in ipairs(item_overlays) do
        if item_overlay.item == item_name then
            return item_overlay.overlay
        end
    end
end

---@param overlaypack OverlaypackAssets
---@param overlay_name string
---@return overlay_atlas_item|nil
---Finds the overlay's source rectangle in its overlaypack atlas.
local function find_overlay_atlas_item(overlaypack, overlay_name)
    for _, overlay in ipairs(overlaypack.overlay_atlas) do
        if overlay.overlay == overlay_name then
            return overlay
        end
    end
end

---@param overlay overlay_atlas_item
---@param setting overlaypack_setting
---@param overlaypack OverlaypackAssets
---@return RenderIconOverlay
---Collects overlay source and placement data for the dedicated icon renderer.
local function create_render_overlay(overlay, setting, overlaypack)
    return {
        source = {
            atlas_path = overlaypack.atlas_path,
            x = overlay.x,
            y = overlay.y,
            width = overlay.width,
            height = overlay.height,
        },
        x = setting.x,
        y = setting.y,
        scale = setting.scale,
    }
end

---@param registry Registry
---@param draft_settings settings
---@param item_name string
---@return RenderIconOverlay[]
---Builds all overlay renderer inputs that apply to one item.
local function build_render_overlays(registry, draft_settings, item_name)
    ---@type RenderIconOverlay[]
    local overlays = {}

    for _, setting in ipairs(draft_settings.overlaypacks) do
        local overlaypack = registry.overlaypacks[setting.name]
        if overlaypack ~= nil then
            local overlay_name = find_item_overlay_name(overlaypack, draft_settings.texturepack, item_name)
            local overlay = overlay_name ~= nil and find_overlay_atlas_item(overlaypack, overlay_name) or nil
            if overlay ~= nil then
                table.insert(overlays, create_render_overlay(overlay, setting, overlaypack))
            end
        end
    end

    return overlays
end

---@param registry Registry
---@param draft_settings settings
---@param item_name string
---@return PreviewRenderData|nil
---Builds renderer input for exactly one preview icon from the current draft settings.
function prepare_render_data.BuildRenderData(registry, draft_settings, item_name)
    local texturepack = registry.texturepacks[draft_settings.texturepack]
    if texturepack == nil then
        return nil
    end

    local item = find_item(texturepack, item_name)
    if item == nil then
        return nil
    end

    return {
        item = item.item,
        base = {
            atlas_path = texturepack.icons_path,
            x = item.icon_x,
            y = item.icon_y,
            width = item.icon_width,
            height = item.icon_height,
        },
        overlays = build_render_overlays(registry, draft_settings, item_name),
    }
end

return prepare_render_data
