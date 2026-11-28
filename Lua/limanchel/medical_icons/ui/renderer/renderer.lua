local renderer = {}
local Painter = {}
local Painter_mt = { __index = Painter }
local CACHE_LIMIT = 6

local function native_api()
   for _, name in ipairs({ "ImageBackend", "PreviewRenderer", "PreviewSurface" }) do
      LuaUserData.RegisterType("MedicalIcons.V21.Images." .. name)
   end
   local backend = LuaUserData.CreateStatic("MedicalIcons.V21.Images.ImageBackend")
   return {
      create_renderer = function()
         return backend.CreatePreviewRenderer()
      end,
      encode_json = function(value)
         return json.serialize(value)
      end,
   }
end

function renderer.new(registry, api)
   local allowed = {}
   for _, pack in pairs(registry.texturepacks) do
      allowed[pack.icons_path] = true
   end
   for _, pack in pairs(registry.overlaypacks) do
      allowed[pack.atlas_path] = true
   end
   api = api or native_api()
   return setmetatable(
      { api = api, allowed = allowed, engine = api.create_renderer(), entries = {}, disposed = false },
      Painter_mt
   )
end

local function request(self, data)
   local base = data.base
   assert(self.allowed[base.atlas_path], "атлас не принадлежит каталогу")
   local plan = {
      base_path = base.atlas_path,
      base_source = { x = base.x, y = base.y, width = base.width, height = base.height },
      operations = {},
   }
   for _, layer in ipairs(data.overlays) do
      if layer.scale > 0 then
         assert(self.allowed[layer.atlas_path], "атлас не принадлежит каталогу")
         plan.operations[#plan.operations + 1] = {
            atlas_path = layer.atlas_path,
            source = { x = layer.x, y = layer.y, width = layer.width, height = layer.height },
            target = {
               x = layer.offset_x,
               y = layer.offset_y,
               width = layer.target_width,
               height = layer.target_height,
            },
            clip = { x = 0, y = 0, width = base.width, height = base.height },
         }
      end
   end
   return self.api.encode_json(plan)
end

local function get_surface(self, data, width, height)
   for index, entry in ipairs(self.entries) do
      if entry.data == data and entry.width == width and entry.height == height then
         table.remove(self.entries, index)
         self.entries[#self.entries + 1] = entry
         return entry.surface
      end
   end
   -- Освобождаем до создания: в каждый момент живы не более шести GPU-текстур.
   if #self.entries == CACHE_LIMIT then
      local oldest = table.remove(self.entries, 1)
      oldest.surface.Dispose()
   end
   local surface = self.engine.Create(request(self, data), width, height)
   self.entries[#self.entries + 1] = { data = data, width = width, height = height, surface = surface }
   return surface
end

function Painter:draw(batch, component, data, display_scale)
   assert(not self.disposed, "отрисовщик уже освобождён")
   if not data then
      return
   end
   local base, rect = data.base, component.Rect
   local scale = math.min(display_scale, rect.Width / base.width, rect.Height / base.height)
   if scale <= 0 then
      return
   end
   local width = math.min(math.floor(rect.Width), math.max(1, math.floor(base.width * scale + 0.5)))
   local height = math.min(math.floor(rect.Height), math.max(1, math.floor(base.height * scale + 0.5)))
   if width <= 0 or height <= 0 then
      return
   end
   local left = math.floor(rect.X + (rect.Width - width) / 2 + 0.5)
   local top = math.floor(rect.Y + (rect.Height - height) / 2 + 0.5)
   get_surface(self, data, width, height).Draw(batch, left, top)
end

function Painter:clear_cache()
   for _, entry in ipairs(self.entries) do
      entry.surface.Dispose()
   end
   self.entries = {}
end

function Painter:dispose()
   if self.disposed then
      return
   end
   self:clear_cache()
   self.engine.Dispose()
   self.disposed = true
end

return renderer
