local game_adapter = {}

---@param value any
---@return table
local function point(value)
   return { x = value.X, y = value.Y }
end

---@param sprite any
---@param owned_lifetime table?
---@return table?
local function snapshot(sprite, owned_lifetime)
   if not sprite then
      return
   end
   local rect = sprite.SourceRect
   return {
      object = sprite,
      owned_lifetime = owned_lifetime,
      path = sprite.FullPath,
      rect = { x = rect.X, y = rect.Y, width = rect.Width, height = rect.Height },
      origin = point(sprite.RelativeOrigin),
      offset = point(sprite.offset),
      rotation = sprite.rotation,
      depth = sprite.Depth,
      size = point(sprite.size),
   }
end

---@param current table
---@param desired table
---@return boolean
local function unchanged(current, desired)
   if current.path ~= desired.path or current.rotation ~= desired.rotation then
      return false
   end
   for _, key in ipairs({ "x", "y", "width", "height" }) do
      if current.rect[key] ~= desired.rect[key] then
         return false
      end
   end
   return current.origin.x == desired.origin.x
      and current.origin.y == desired.origin.y
      and current.offset.x == desired.offset.x
      and current.offset.y == desired.offset.y
end

---@param sprite any
---@param desired table
local function replace(environment, sprite, desired)
   if not unchanged(snapshot(sprite), desired) then
      sprite.DisposeTexture()
      local rect = desired.rect
      sprite.Init(
         desired.path,
         environment.rectangle(rect.x, rect.y, rect.width, rect.height),
         environment.vector(desired.origin.x, desired.origin.y),
         environment.vector(desired.offset.x, desired.offset.y),
         desired.rotation
      )
   end
   assert(sprite.Loaded, "Текстура не загружена: " .. desired.path)
   if desired.size then
      sprite.size = environment.vector(desired.size.x, desired.size.y)
   end
   sprite.Depth = desired.depth
end

function game_adapter.new(report_error, environment)
   environment = environment
      or { lua = LuaUserData, vector = Vector2, rectangle = Rectangle, sprite = Sprite, game = Game, hook = Hook }
   local lua_api = environment.lua
   for _, name in ipairs({ "Barotrauma.Sprite", "Barotrauma.ItemPrefab" }) do
      if not lua_api.IsRegistered(name) then
         lua_api.RegisterType(name)
      end
   end
   local sprite_type = lua_api["Barotrauma.Sprite"]
   lua_api.MakeMethodAccessible(sprite_type, "Init")
   lua_api.MakeMethodAccessible(sprite_type, "DisposeTexture")
   lua_api.MakeFieldAccessible(sprite_type, "offset")
   lua_api.MakeMethodAccessible(lua_api["Barotrauma.ItemPrefab"], "set_InventoryIcon")
   local prefabs = lua_api.CreateStatic("Barotrauma.ItemPrefab")
   local items = lua_api.CreateStatic("Barotrauma.Item")
   local created_icons = {}
   local api = { report_error = report_error }
   function api.list_prefabs()
      local result = {}
      for prefab in prefabs.Prefabs do
         result[#result + 1] = {
            id = tostring(prefab.Identifier.Value),
            variant_of = tostring(prefab.VariantOf.Value),
            reference = prefab,
         }
      end
      return result
   end
   function api.list_items()
      local result = {}
      for item in items.ItemList do
         result[#result + 1] = item
      end
      return result
   end
   function api.read_sprites(entry)
      local prefab = entry.reference
      local owned = created_icons[prefab]
      local lifetime = owned and owned.sprite == prefab.InventoryIcon and owned.lifetime or nil
      return { icon = snapshot(prefab.InventoryIcon, lifetime), world = snapshot(prefab.Sprite) }
   end
   function api.write_sprites(entry, spec)
      local prefab = entry.reference
      if spec.icon then
         local removed = spec.icon.owned_lifetime and spec.icon.owned_lifetime.removed
         local icon = spec.icon.object or prefab.InventoryIcon
         if removed then
            icon = prefab.InventoryIcon
         end
         local owned = created_icons[prefab]
         local foreign = removed and icon and (not owned or owned.sprite ~= icon)
         if not foreign then
            if not icon then
               local rect = spec.icon.rect
               local sprite = environment.sprite(
                  spec.icon.path,
                  environment.rectangle(rect.x, rect.y, rect.width, rect.height),
                  environment.vector(spec.icon.origin.x, spec.icon.origin.y),
                  spec.icon.rotation
               )
               prefab.set_InventoryIcon(sprite)
               created_icons[prefab] = { sprite = sprite, lifetime = { removed = false } }
               icon = sprite
            end
            replace(environment, icon, spec.icon)
         end
      elseif created_icons[prefab] then
         local owned = created_icons[prefab]
         owned.sprite.Remove()
         owned.lifetime.removed = true
         created_icons[prefab] = nil
         if prefab.InventoryIcon == owned.sprite then
            prefab.set_InventoryIcon(nil)
         end
      end
      if spec.world then
         local world = spec.world.object or prefab.Sprite
         assert(world, "У предмета отсутствует мировой спрайт: " .. entry.id)
         replace(environment, world, spec.world)
      end
   end
   function api.item_id(item)
      return tostring(item.Prefab.Identifier.Value)
   end
   function api.read_holdable(item)
      if item.Removed then
         return
      end
      local holdable = environment.game.GetHoldableComponent(item)
      if not holdable then
         return
      end
      local first, second = point(holdable.Handle1), point(holdable.Handle2)
      if item.FlippedX then
         first.x, second.x = -first.x, -second.x
      end
      return { hold_angle = holdable.HoldAngle, handle1 = first, handle2 = second }
   end
   function api.write_holdable(item, value)
      if item.Removed then
         return
      end
      local holdable = environment.game.GetHoldableComponent(item)
      if not holdable then
         return
      end
      holdable.HoldAngle = value.hold_angle
      holdable.Handle1 = environment.vector(value.handle1.x, value.handle1.y)
      holdable.Handle2 = environment.vector(value.handle2.x, value.handle2.y)
   end
   function api.subscribe_created(id, callback)
      environment.hook.Add("item.created", id, callback)
   end
   function api.unsubscribe_created(id)
      environment.hook.Remove("item.created", id)
   end
   function api.subscribe_removed(id, callback)
      environment.hook.Add("item.removed", id, callback)
   end
   function api.unsubscribe_removed(id)
      environment.hook.Remove("item.removed", id)
   end
   return api
end

return game_adapter
