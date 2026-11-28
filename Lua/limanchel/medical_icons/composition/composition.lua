local render_data = require("limanchel.medical_icons.ui.render_data.render_data")
local errors = require("limanchel.pkg.goerrors.v0_1_0.goerrors")
local composition = {}
local catalog = require("limanchel.medical_icons.ui.catalog.catalog")
local Composer = {}
local Composer_mt = { __index = Composer }

function composition.new(options)
   assert(type(options.registry) == "table" and type(options.backend) == "table", "нужны registry и backend")
   assert(type(options.cache_path) == "string" and options.cache_path ~= "", "нужен путь кэша")
   return setmetatable(
      { registry = options.registry, backend = options.backend, cache_path = options.cache_path },
      Composer_mt
   )
end

function Composer:plan(settings)
   local valid, validation_error = pcall(catalog.validate, self.registry)
   if not valid then
      return nil, errors.new("Непригодный каталог атласов: " .. tostring(validation_error))
   end
   local pack = self.registry.texturepacks[settings.texturepack]
   if not pack then
      return nil, errors.new("отсутствует текстурпак: " .. tostring(settings.texturepack))
   end
   for _, setting in ipairs(settings.overlaypacks) do
      if not self.registry.overlaypacks[setting.name] then
         return nil, errors.new("отсутствует набор меток: " .. tostring(setting.name))
      end
   end
   local plan = { base_path = pack.icons_path, operations = {} }
   -- Внешний цикл по слоям сохраняет порядок даже для перекрывающихся записей атласа.
   for layer_index in ipairs(settings.overlaypacks) do
      for _, item in ipairs(pack.item_atlas) do
         local data = render_data.build(self.registry, {
            texturepack = settings.texturepack,
            overlaypacks = { settings.overlaypacks[layer_index] },
         }, item.item)
         for _, layer in ipairs(data.overlays) do
            plan.operations[#plan.operations + 1] = {
               atlas_path = layer.atlas_path,
               source = { x = layer.x, y = layer.y, width = layer.width, height = layer.height },
               target = {
                  x = item.icon_x + layer.offset_x,
                  y = item.icon_y + layer.offset_y,
                  width = layer.target_width,
                  height = layer.target_height,
               },
               clip = { x = item.icon_x, y = item.icon_y, width = item.icon_width, height = item.icon_height },
            }
         end
      end
   end
   return plan
end

function Composer:build(settings)
   local plan, err = self:plan(settings)
   if not plan then
      return nil, err
   end
   local signature
   signature, err = self.backend.fingerprint(plan)
   if not signature then
      return nil, err
   end
   assert(type(signature) == "string" and signature:match("^[%w_-]+$"), "неверный fingerprint backend")
   local path = self.cache_path .. "/" .. signature .. ".png"
   local found = false
   if self.backend.exists then
      found, err = self.backend.exists(path)
      if found == nil then
         return nil, err
      end
   end
   if not found then
      local ok
      ok, err = self.backend.compose(plan, path)
      if not ok then
         return nil, err
      end
   end
   return { icon_atlas_path = path, texturepack = settings.texturepack, signature = signature }
end

return composition
