local catalog = {}

local Catalog = {}
local Catalog_mt = { __index = Catalog }

---@param self medical_icons.ui.Catalog
---@param path string
---@param optional boolean
---@return table
local function read_json(self, path, optional)
   local content = self.read_text(path)
   if content == nil and optional then
      return {}
   end
   assert(type(content) == "string", "не удалось прочитать " .. path)
   local value = self.decode_json(content)
   assert(type(value) == "table", "ожидался массив JSON: " .. path)
   return value
end

---@param names string[]
local function validate_names(names)
   local used = {}
   for _, name in ipairs(names) do
      assert(
         type(name) == "string" and name ~= "" and not name:find("[/\\]") and not name:find("..", 1, true),
         "неверное имя набора"
      )
      assert(not used[name], "повтор имени набора")
      used[name] = true
   end
end

function catalog.new(options)
   assert(
      type(options.mod_path) == "string"
         and type(options.read_text) == "function"
         and type(options.decode_json) == "function",
      "нужны путь, чтение файлов и декодер JSON"
   )
   return setmetatable(
      { mod_path = options.mod_path, read_text = options.read_text, decode_json = options.decode_json },
      Catalog_mt
   )
end

function Catalog:load()
   local root = self.mod_path .. "/assets"
   local registry = {
      texturepack_names = read_json(self, root .. "/texturepacks/index.json", false),
      overlaypack_names = read_json(self, root .. "/overlaypacks/index.json", false),
      texturepacks = {},
      overlaypacks = {},
   }
   validate_names(registry.texturepack_names)
   validate_names(registry.overlaypack_names)
   for _, name in ipairs(registry.texturepack_names) do
      local path = root .. "/texturepacks/" .. name
      registry.texturepacks[name] = {
         name = name,
         icons_path = path .. "/icons.png",
         sprites_path = path .. "/sprites.png",
         item_atlas = read_json(self, path .. "/item_atlas.json", false),
      }
   end
   for _, name in ipairs(registry.overlaypack_names) do
      local path = root .. "/overlaypacks/" .. name
      local pack = {
         name = name,
         atlas_path = path .. "/atlas.png",
         overlay_atlas = read_json(self, path .. "/overlay_atlas.json", false),
         item_overlays = {},
      }
      for _, texturepack in ipairs(registry.texturepack_names) do
         pack.item_overlays[texturepack] = read_json(self, path .. "/item_overlays/" .. texturepack .. ".json", true)
      end
      registry.overlaypacks[name] = pack
   end
   return registry
end

return catalog
