local catalog = {}

local Catalog = {}
local Catalog_mt = { __index = Catalog }

---@param values any
---@param context string
local function validate_array(values, context)
   assert(type(values) == "table", context .. ": нужен массив")
   local count, maximum = 0, 0
   for key in pairs(values) do
      assert(
         type(key) == "number" and key >= 1 and key < math.huge and key % 1 == 0,
         context .. ": неверный индекс"
      )
      count, maximum = count + 1, math.max(maximum, key)
   end
   assert(count == maximum, context .. ": массив содержит пропуски")
end

---@param value any
---@return boolean
local function is_identifier(value)
   return type(value) == "string" and value ~= "" and value == value:match("^%s*(.-)%s*$") and not value:find("%c")
end

---@param name any
local function validate_pack_name(name)
   assert(
      is_identifier(name) and not name:find("[/\\]") and not name:find("..", 1, true),
      "неверное имя набора"
   )
end

---@param row table
---@param prefix string
local function validate_rect(row, prefix)
   for _, field in ipairs({ "x", "y", "width", "height" }) do
      local value = row[prefix .. field]
      local minimum = (field == "width" or field == "height") and 1 or 0
      assert(
         type(value) == "number" and value >= minimum and value < math.huge and value % 1 == 0,
         "неверный прямоугольник: " .. prefix .. field
      )
   end
end

---@param rows table[]
---@param field string
---@return table<string, table>
local function index_rows(rows, field)
   validate_array(rows, field)
   local index = {}
   for _, row in ipairs(rows) do
      assert(
         type(row) == "table" and is_identifier(row[field]),
         "неверный идентификатор: " .. field
      )
      assert(not index[row[field]], "повтор идентификатора: " .. row[field])
      index[row[field]] = row
   end
   return index
end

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
   validate_array(value, path)
   return value
end

---@param names string[]
local function validate_names(names)
   validate_array(names, "имена наборов")
   local used = {}
   for _, name in ipairs(names) do
      validate_pack_name(name)
      assert(not used[name], "повтор имени набора")
      used[name] = true
   end
end

function catalog.validate(registry)
   assert(
      type(registry) == "table" and type(registry.texturepacks) == "table" and type(registry.overlaypacks) == "table",
      "нужен каталог наборов"
   )
   local items_by_pack = {}
   for name, pack in pairs(registry.texturepacks) do
      validate_pack_name(name)
      assert(
         type(pack) == "table" and is_identifier(pack.icons_path) and is_identifier(pack.sprites_path),
         "нужны пути атласов предметов"
      )
      local items = index_rows(pack.item_atlas, "item")
      items_by_pack[name] = items
      for _, row in ipairs(pack.item_atlas) do
         assert(is_identifier(row.texture), "нужен идентификатор текстуры предмета")
         validate_rect(row, "icon_")
         validate_rect(row, "sprite_")
      end
   end
   for name, pack in pairs(registry.overlaypacks) do
      validate_pack_name(name)
      assert(
         type(pack) == "table" and is_identifier(pack.atlas_path),
         "нужен путь атласа оверлеев"
      )
      local overlays = index_rows(pack.overlay_atlas, "overlay")
      for _, row in ipairs(pack.overlay_atlas) do
         validate_rect(row, "")
      end
      assert(type(pack.item_overlays) == "table", "нужны привязки оверлеев")
      for texturepack, mappings in pairs(pack.item_overlays) do
         local items = items_by_pack[texturepack]
         assert(items, "неизвестный текстурпак привязок: " .. tostring(texturepack))
         index_rows(mappings, "item")
         for _, row in ipairs(mappings) do
            assert(items[row.item], "неизвестный предмет привязки: " .. row.item)
            assert(
               is_identifier(row.overlay) and overlays[row.overlay],
               "неизвестный оверлей привязки: " .. tostring(row.overlay)
            )
         end
      end
   end
   return true
end

---@param self medical_icons.ui.Catalog
---@param registry medical_icons.ui.Registry
local function validate_image_bounds(self, registry)
   if not self.read_image_size then
      return
   end
   local function check(path, rows, prefix)
      local size = self.read_image_size(path)
      assert(type(size) == "table", "неверный размер PNG: " .. path)
      validate_rect({ x = 0, y = 0, width = size.width, height = size.height }, "")
      for _, row in ipairs(rows) do
         assert(
            row[prefix .. "x"] + row[prefix .. "width"] <= size.width
               and row[prefix .. "y"] + row[prefix .. "height"] <= size.height,
            "прямоугольник выходит за PNG: " .. path
         )
      end
   end
   for _, pack in pairs(registry.texturepacks) do
      check(pack.icons_path, pack.item_atlas, "icon_")
      check(pack.sprites_path, pack.item_atlas, "sprite_")
   end
   for _, pack in pairs(registry.overlaypacks) do
      check(pack.atlas_path, pack.overlay_atlas, "")
   end
end

function catalog.new(options)
   assert(
      type(options.mod_path) == "string"
         and type(options.read_text) == "function"
         and type(options.decode_json) == "function",
      "нужны путь, чтение файлов и декодер JSON"
   )
   assert(
      options.read_image_size == nil or type(options.read_image_size) == "function",
      "нужен callback размеров PNG"
   )
   return setmetatable({
      mod_path = options.mod_path,
      read_text = options.read_text,
      decode_json = options.decode_json,
      read_image_size = options.read_image_size,
   }, Catalog_mt)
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
   catalog.validate(registry)
   validate_image_bounds(self, registry)
   return registry
end

return catalog
