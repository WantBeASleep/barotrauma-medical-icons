local busted = require("busted")
local assert = require("luassert")
local module = require("limanchel.medical_icons.game_adapter.game_adapter")

local function fixture()
   local function vector(x, y)
      return { X = x, Y = y }
   end
   local function rectangle(x, y, width, height)
      return { X = x, Y = y, Width = width, Height = height }
   end
   local sprite = {
      FullPath = "original.png",
      SourceRect = rectangle(0, 0, 16, 16),
      RelativeOrigin = vector(0.5, 0.5),
      offset = vector(2, 3),
      rotation = 0,
      Depth = 0.5,
      size = vector(32, 40),
      Loaded = true,
   }
   function sprite.DisposeTexture()
      sprite.Loaded = false
   end
   function sprite.Init(path, rect, origin, offset, rotation)
      sprite.FullPath, sprite.SourceRect, sprite.RelativeOrigin, sprite.offset, sprite.rotation =
         path, rect, origin, offset, rotation
      sprite.size = vector(rect.Width, rect.Height)
      sprite.Loaded = path ~= "missing.png"
   end
   local prefab = { InventoryIcon = sprite, Sprite = sprite, Identifier = { Value = "a" }, VariantOf = { Value = "" } }
   function prefab.set_InventoryIcon(value)
      prefab.InventoryIcon = value
   end
   sprite.removals = 0
   function sprite.Remove()
      sprite.removals = sprite.removals + 1
   end
   local native = {
      IsRegistered = function()
         return true
      end,
      RegisterType = function() end,
      MakeMethodAccessible = function() end,
      MakeFieldAccessible = function() end,
   }
   function native.CreateStatic()
      return {}
   end
   local item = { FlippedX = true, Removed = false }
   local values = { HoldAngle = 3, Handle1 = vector(-4, 5), Handle2 = vector(-6, 7) }
   local hold = setmetatable({}, {
      __index = function(_, key)
         return values[key]
      end,
      __newindex = function(_, key, value)
         if key == "Handle1" or key == "Handle2" then
            values[key] = vector(item.FlippedX and -value.X or value.X, value.Y)
         else
            values[key] = value
         end
      end,
   })
   native.hooks = { ["item.created"] = { foreign = true }, ["item.removed"] = { foreign = true } }
   local api = module.new(function() end, {
      lua = native,
      vector = vector,
      rectangle = rectangle,
      sprite = function()
         return sprite
      end,
      game = {
         GetHoldableComponent = function()
            return hold
         end,
      },
      hook = {
         Add = function(event, id, callback)
            native.hooks[event] = native.hooks[event] or {}
            native.hooks[event][id] = callback
         end,
         Remove = function(event, id)
            native.hooks[event][id] = nil
         end,
      },
   })
   return api, { reference = prefab, id = "a" }, sprite, item, hold, native.hooks
end

busted.describe("Нативный адаптер внешнего вида", function()
   busted.it(
      "отсутствующий PNG не превращается в успешное применение",
      function()
         local api, entry = fixture()
         local desired = api.read_sprites(entry)
         desired.icon.path = "missing.png"
         assert.has_error(function()
            api.write_sprites(entry, desired)
         end)
      end
   )
   busted.it(
      "восстановление возвращает XML size, отличный от source rectangle",
      function()
         local api, entry, sprite = fixture()
         local original = api.read_sprites(entry)
         local desired = api.read_sprites(entry)
         desired.icon.path = "generated.png"
         desired.world.path = "generated.png"
         desired.icon.size = nil
         desired.world.size = nil
         api.write_sprites(entry, desired)
         api.write_sprites(entry, original)
         assert.are.same({ X = 32, Y = 40 }, sprite.size)
      end
   )
   busted.it(
      "snapshot отражённого предмета не инвертирует ручки дважды",
      function()
         local api, _, _, item, hold = fixture()
         local original = api.read_holdable(item)
         api.write_holdable(item, original)
         assert.are.equal(-4, hold.Handle1.X)
         assert.are.equal(-6, hold.Handle2.X)
      end
   )
end)

busted.describe("Callbacks удаления адаптера", function()
   busted.it(
      "передаёт item.removed и снимает только указанные id обоих событий",
      function()
         local api, _, _, item, _, hooks = fixture()
         local received
         api.subscribe_created("own_created", function() end)
         api.subscribe_removed("own_removed", function(value)
            received = value
         end)
         hooks["item.removed"].own_removed(item)
         assert.are.equal(item, received)
         api.unsubscribe_created("own_created")
         api.unsubscribe_removed("own_removed")
         assert.are.same({ ["item.created"] = { foreign = true }, ["item.removed"] = { foreign = true } }, hooks)
      end
   )
end)

busted.describe("Владение Sprite при восстановлении", function()
   busted.it(
      "изначальный nil: освобождает свою иконку ровно раз и сохраняет чужую замену",
      function()
         local api, entry, owned = fixture()
         local desired = api.read_sprites(entry)
         desired.icon.object, desired.world = nil, nil
         desired.icon.path = "modded.png"
         entry.reference.InventoryIcon, entry.reference.Sprite = nil, nil
         local original = api.read_sprites(entry)
         api.write_sprites(entry, desired)
         assert.are.equal(owned, entry.reference.InventoryIcon)
         local _, _, foreign = fixture()
         foreign.FullPath = "foreign.png"
         entry.reference.InventoryIcon = foreign
         api.write_sprites(entry, original)
         assert.are.equal(foreign, entry.reference.InventoryIcon)
         assert.are.equal("foreign.png", foreign.FullPath)
         assert.are.equal(1, owned.removals)
         api.write_sprites(entry, original)
         assert.are.equal(foreign, entry.reference.InventoryIcon)
         assert.are.equal(1, owned.removals)
      end
   )

   busted.it(
      "восстанавливает сохранённый объект, оставляя чужие inventory и world ссылки неизменными",
      function()
         local api, entry, saved = fixture()
         local original = api.read_sprites(entry)
         local desired = api.read_sprites(entry)
         desired.icon.path, desired.world.path = "modded.png", "modded.png"
         api.write_sprites(entry, desired)
         local _, _, foreign = fixture()
         foreign.FullPath = "foreign.png"
         entry.reference.InventoryIcon, entry.reference.Sprite = foreign, foreign
         api.write_sprites(entry, original)
         assert.are.equal(foreign, entry.reference.InventoryIcon)
         assert.are.equal(foreign, entry.reference.Sprite)
         assert.are.equal("foreign.png", foreign.FullPath)
         assert.are.equal("original.png", saved.FullPath)
         assert.are.same({ X = 32, Y = 40 }, saved.size)
         assert.are.equal(0, saved.removals)
         assert.are.equal(0, foreign.removals)
      end
   )
end)
