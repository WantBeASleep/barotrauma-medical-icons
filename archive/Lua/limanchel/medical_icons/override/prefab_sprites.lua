---@class OverridePrefabSpritesContext
---@field icon_atlas_full_path string
---@field sprite_atlas_path string
---@field defaults ConfigDefaults

---@class OverridePrefabSprites
---@field make_sprite_init_accessible fun()
---@field apply fun(prefab: Barotrauma.ItemPrefab, atlas_item: item_atlas_item, context: OverridePrefabSpritesContext)

---@type OverridePrefabSprites
local prefab_sprites = {}

---@return nil
---Allows LuaCs to call Barotrauma.Sprite.Init for runtime prefab sprite replacement.
function prefab_sprites.make_sprite_init_accessible()
    local sprite_descriptor = LuaUserData["Barotrauma.Sprite"]
    LuaUserData.MakeMethodAccessible(sprite_descriptor, "Init")
end

---@param atlas_item item_atlas_item
---@return Microsoft.Xna.Framework.Rectangle
---Creates the source rectangle used by the inventory icon sprite.
local function create_icon_rectangle(atlas_item)
    return Rectangle(atlas_item.icon_x, atlas_item.icon_y, atlas_item.icon_width, atlas_item.icon_height)
end

---@param atlas_item item_atlas_item
---@return Microsoft.Xna.Framework.Rectangle
---Creates the source rectangle used by the in-world item sprite.
local function create_sprite_rectangle(atlas_item)
    return Rectangle(atlas_item.sprite_x, atlas_item.sprite_y, atlas_item.sprite_width, atlas_item.sprite_height)
end

---@param prefab Barotrauma.ItemPrefab
---@param atlas_item item_atlas_item
---@param context OverridePrefabSpritesContext
---@return nil
---Repoints one item prefab to the generated icon atlas and selected texturepack sprite atlas.
function prefab_sprites.apply(prefab, atlas_item, context)
    if prefab == nil then
        error("prefab is required")
    end
    if atlas_item == nil then
        error("atlas_item is required")
    end
    if context == nil then
        error("prefab sprite context is required")
    end

    ---@diagnostic disable-next-line: invisible
    prefab.InventoryIcon.Init(
        context.icon_atlas_full_path,
        create_icon_rectangle(atlas_item),
        context.defaults.icon_origin,
        nil,
        context.defaults.sprite_rotation
    )

    ---@diagnostic disable-next-line: invisible
    prefab.Sprite.Init(
        context.sprite_atlas_path,
        create_sprite_rectangle(atlas_item),
        context.defaults.sprite_origin,
        nil,
        context.defaults.sprite_rotation
    )
    prefab.Sprite.Depth = context.defaults.sprite_depth
end

return prefab_sprites
