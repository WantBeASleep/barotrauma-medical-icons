local busted = require("busted")
local assert = require("luassert")
local module = require("limanchel.medical_icons.game_adapter.game_adapter")

local function fixture(sprite_factory)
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
      assert.is_not_true(sprite.removed)
      sprite.Loaded = false
   end
   function sprite.Init(path, rect, origin, offset, rotation)
      assert.is_not_true(sprite.removed)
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
      sprite.removed, sprite.Loaded = true, false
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
      sprite = sprite_factory or function()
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

local function absent_icon_fixture()
   local created = {}
   local api, entry = fixture(function()
      local _, _, sprite = fixture()
      created[#created + 1] = sprite
      return sprite
   end)
   local desired = api.read_sprites(entry)
   desired.icon.object, desired.world = nil, nil
   desired.icon.path = "pack-a.png"
   entry.reference.InventoryIcon, entry.reference.Sprite = nil, nil
   local original = api.read_sprites(entry)
   api.write_sprites(entry, desired)
   return api, entry, created, original, api.read_sprites(entry)
end

busted.describe("Откат после удаления собственной иконки", function()
   busted.it(
      "воссоздаёт removed snapshot в пустом слоте после ошибки следующего prefab",
      function()
         local api, entry, created, original, applied = absent_icon_fixture()
         local changed = pcall(function()
            api.write_sprites(entry, original)
            error("next prefab failed")
         end)
         assert.is_false(changed)
         assert.is_nil(entry.reference.InventoryIcon)
         assert.are.equal(1, created[1].removals)
         local restored, cause = pcall(api.write_sprites, entry, applied)
         assert.is_true(restored, tostring(cause))
         assert.are.equal(2, #created)
         assert.are.equal(created[2], entry.reference.InventoryIcon)
         assert.are_not.equal(created[1], entry.reference.InventoryIcon)
         assert.are.equal("pack-a.png", created[2].FullPath)
         assert.are.same({ X = 32, Y = 40 }, created[2].size)
         assert.are.equal(applied.icon.depth, created[2].Depth)
         assert.is_true(created[2].Loaded)
         api.write_sprites(entry, applied)
         assert.are.equal(2, #created)
         assert.are.equal(1, created[1].removals)
         api.write_sprites(entry, original)
         api.write_sprites(entry, original)
         assert.is_nil(entry.reference.InventoryIcon)
         assert.are.equal(1, created[1].removals)
         assert.are.equal(1, created[2].removals)
      end
   )

   busted.it(
      "removed snapshot не затрагивает чужую иконку, занявшую слот",
      function()
         local api, entry, created, original, applied = absent_icon_fixture()
         api.write_sprites(entry, original)
         local _, _, foreign = fixture()
         foreign.FullPath = "foreign.png"
         entry.reference.InventoryIcon = foreign
         local restored, cause = pcall(api.write_sprites, entry, applied)
         assert.is_true(restored, tostring(cause))
         assert.are.equal(foreign, entry.reference.InventoryIcon)
         assert.are.equal("foreign.png", foreign.FullPath)
         assert.are.equal(0, foreign.removals)
         assert.are.equal(1, created[1].removals)
         assert.are.equal(1, #created)
      end
   )
end)

busted.describe("Транзакция application с собственной иконкой адаптера", function()
   busted.it(
      "Apply B возвращает Apply A после удаления A-only icon и ошибки следующего prefab",
      function()
         local created = {}
         local api, first = fixture(function()
            local _, _, sprite = fixture()
            created[#created + 1] = sprite
            return sprite
         end)
         first.reference.InventoryIcon = nil
         local _, second = fixture()
         second.id = "b"
         api.list_prefabs = function()
            return { first, second }
         end
         api.list_items = function()
            return {}
         end
         local function metadata(id)
            return {
               item = id,
               texture = "plain",
               icon_x = 0,
               icon_y = 0,
               icon_width = 16,
               icon_height = 16,
               sprite_x = 0,
               sprite_y = 0,
               sprite_width = 16,
               sprite_height = 16,
            }
         end
         local app = require("limanchel.medical_icons.application.application").new({
            registry = {
               texturepacks = {
                  first = { sprites_path = "first-world.png", item_atlas = { metadata("a") } },
                  second = { sprites_path = "missing.png", item_atlas = { metadata("b") } },
               },
            },
            game = api,
            appearance = { get = function() end },
         })
         assert.is_true(app:apply({ texturepack = "first", icon_atlas_path = "first-icons.png" }))
         assert.are.equal(1, #created)
         local applied, err = app:apply({ texturepack = "second", icon_atlas_path = "second-icons.png" })
         assert.is_nil(applied)
         assert.matches("missing.png", err:error(), 1, true)
         assert.are.equal(2, #created)
         assert.are.equal(created[2], first.reference.InventoryIcon)
         assert.are.equal("first-icons.png", first.reference.InventoryIcon.FullPath)
         assert.is_true(first.reference.InventoryIcon.Loaded)
         assert.are.equal("first-world.png", first.reference.Sprite.FullPath)
         assert.are.equal("original.png", second.reference.InventoryIcon.FullPath)
         assert.are.equal(1, created[1].removals)
         assert.is_true(app:stop())
         assert.is_nil(first.reference.InventoryIcon)
         assert.are.equal(1, created[1].removals)
         assert.are.equal(1, created[2].removals)
      end
   )
end)
