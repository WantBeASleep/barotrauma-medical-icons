---@class MedicalIconsOverride
---@field apply fun(texturepack_name: string, icon_atlas_path: string, registry: Registry, config: Config, storage: storage.Service)

local _, LUA_PATH, log = ...

---@type OverrideAtlasIndexBuilder
local atlas_index = assert(loadfile(LUA_PATH .. "/override/atlas_index.lua"))()

---@type OverrideIconAtlasPath
local icon_atlas_path_resolver = assert(loadfile(LUA_PATH .. "/override/icon_atlas_path.lua"))()

---@type OverridePrefabSprites
local prefab_sprites = assert(loadfile(LUA_PATH .. "/override/prefab_sprites.lua"))()

---@type OverrideHoldableSettings
local holdable_settings = assert(loadfile(LUA_PATH .. "/override/holdable_settings.lua"))(nil, nil, log)

---@type MedicalIconsOverride
local override = {}

---@param texturepack_name string
---@param registry Registry
---@return TexturepackAssets
---Resolves the selected texturepack assets from the already initialized registry.
local function get_texturepack_assets(texturepack_name, registry)
    if texturepack_name == nil or texturepack_name == "" then
        error("texturepack_name is required")
    end
    if registry == nil then
        error("registry is required")
    end

    local texturepack = registry.texturepacks[texturepack_name]
    if texturepack == nil then
        error("texturepack is not registered: " .. texturepack_name)
    end

    return texturepack
end

---@param config Config
---@return ConfigDefaults
---Reads required default sprite settings from the project config.
local function get_defaults(config)
    if config == nil then
        error("config is required")
    end
    if config.default_settings == nil then
        error("config.default_settings is required")
    end

    return config.default_settings
end

---@param texturepack_name string
---@param config Config
---@return TexturepackConfig|nil
---Reads optional texture-specific holdable settings for the selected texturepack.
local function get_texturepack_config(texturepack_name, config)
    if config.texturepacks == nil then
        error("config.texturepacks is required")
    end

    return config.texturepacks[texturepack_name]
end

---@param atlas OverrideAtlasIndex
---@param context OverridePrefabSpritesContext
---@return integer
---Applies prefab icon and sprite replacements for every item declared in the atlas.
local function apply_prefab_sprites(atlas, context)
    local applied_count = 0

    for _, atlas_item in ipairs(atlas.items) do
        local prefab = Game.GetItemPrefab(atlas_item.item)
        if prefab == nil then
            if log ~= nil and log.warn ~= nil then
                log:warn(
                    string.format("item prefab '%s' not found; skipping icon and sprite override", atlas_item.item)
                )
            end
        else
            prefab_sprites.apply(prefab, atlas_item, context)
            applied_count = applied_count + 1
        end
    end

    return applied_count
end

---@param texturepack_name string
---@param icon_atlas_path string
---@param registry Registry
---@param config Config
---@param storage storage.Service
---@return nil
---Applies generated icons, selected texturepack sprites, and future item holdable settings.
function override.apply(texturepack_name, icon_atlas_path, registry, config, storage)
    local texturepack = get_texturepack_assets(texturepack_name, registry)
    local defaults = get_defaults(config)
    local texturepack_config = get_texturepack_config(texturepack_name, config)
    local atlas = atlas_index.build(texturepack.item_atlas)
    local icon_atlas_full_path = icon_atlas_path_resolver.resolve(storage, icon_atlas_path)

    prefab_sprites.make_sprite_init_accessible()
    holdable_settings.set_state({
        atlas_by_item = atlas.by_item,
        texturepack_config = texturepack_config,
    })
    holdable_settings.register_item_created_hook()

    local applied_count = apply_prefab_sprites(atlas, {
        icon_atlas_full_path = icon_atlas_full_path,
        sprite_atlas_path = texturepack.sprites_path,
        defaults = defaults,
    })

    if log ~= nil and log.info ~= nil then
        log:info(
            string.format("Medical Icons override applied: texturepack=%s, prefabs=%d", texturepack_name, applied_count)
        )
    end
end

return override
