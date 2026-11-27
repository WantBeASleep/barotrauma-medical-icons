local renderer = {}

local Painter = {}
local Painter_mt = { __index = Painter }

---@return table
local function native_api()
   return {
      sprite = function(path)
         return Sprite(path, Rectangle(0, 0, 1, 1), Vector2(0, 0), 0)
      end,
      vector = function(x, y)
         return Vector2(x, y)
      end,
      rectangle = function(x, y, width, height)
         return Rectangle(x, y, width, height)
      end,
      white = Color.White,
      zero = Vector2(0, 0),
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
   return setmetatable({ api = api or native_api(), allowed = allowed, sprites = {}, disposed = false }, Painter_mt)
end

---@param self medical_icons.ui.Painter
---@param batch any
---@param source medical_icons.ui.IconSource
---@param x number
---@param y number
---@param scale number
---@param width number
---@param height number
local function draw_source(self, batch, source, x, y, scale, width, height)
   if scale <= 0 or width <= 0 or height <= 0 then
      return
   end
   assert(self.allowed[source.atlas_path], "атлас не принадлежит каталогу")
   local sprite = self.sprites[source.atlas_path]
   if not sprite then
      sprite = self.api.sprite(source.atlas_path)
      self.sprites[source.atlas_path] = sprite
   end
   sprite.SourceRect = self.api.rectangle(source.x, source.y, width, height)
   sprite.Draw(batch, self.api.vector(x, y), self.api.white, self.api.zero, 0, scale)
end

function Painter:draw(sprite_batch, component, draw_data, display_scale)
   assert(not self.disposed, "отрисовщик уже освобождён")
   if not draw_data then
      return
   end
   local base, rect = draw_data.base, component.Rect
   local scale = math.min(display_scale, rect.Width / base.width, rect.Height / base.height)
   local left = rect.X + (rect.Width - base.width * scale) / 2
   local top = rect.Y + (rect.Height - base.height * scale) / 2
   draw_source(self, sprite_batch, base, left, top, scale, base.width, base.height)
   for _, layer in ipairs(draw_data.overlays) do
      if layer.scale > 0 then
         local width = math.min(layer.width, math.floor((base.width - layer.offset_x) / layer.scale))
         local height = math.min(layer.height, math.floor((base.height - layer.offset_y) / layer.scale))
         draw_source(
            self,
            sprite_batch,
            layer,
            left + layer.offset_x * scale,
            top + layer.offset_y * scale,
            scale * layer.scale,
            width,
            height
         )
      end
   end
end

function Painter:dispose()
   if self.disposed then
      return
   end
   for path, sprite in pairs(self.sprites) do
      sprite.Remove()
      self.sprites[path] = nil
   end
   self.disposed = true
end

return renderer
