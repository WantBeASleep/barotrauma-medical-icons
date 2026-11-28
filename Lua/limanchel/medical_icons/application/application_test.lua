local busted = require("busted")
local assert = require("luassert")

local function copy(value)
   if type(value) ~= "table" then
      return value
   end
   local result = {}
   for key, item in pairs(value) do
      result[key] = copy(item)
   end
   return result
end

local function fixture()
   local loaded, module = pcall(require, "limanchel.medical_icons.application.application")
   assert.is_true(loaded, tostring(module))
   local prefabs =
      { { id = "a", variant_of = "" }, { id = "variant", variant_of = "a" }, { id = "b", variant_of = "" } }
   for _, prefab in ipairs(prefabs) do
      prefab.visual = { original = prefab.id }
   end
   local items = { { id = "a", hold = { hold_angle = 1 } }, { id = "variant", hold = { hold_angle = 2 } } }
   local world =
      { hook = nil, fail_at = nil, writes = 0, created_hooks = { foreign = true }, removed_hooks = { foreign = true } }
   local game = {
      list_prefabs = function()
         if world.fail_enum then
            error("registry unavailable")
         end
         return prefabs
      end,
      list_items = function()
         return items
      end,
      read_sprites = function(prefab)
         return copy(prefab.visual)
      end,
      write_sprites = function(prefab, spec)
         world.writes = world.writes + 1
         if world.writes == world.fail_at then
            error("texture failed")
         end
         prefab.visual = copy(spec)
      end,
      item_id = function(item)
         return item.id
      end,
      read_holdable = function(item)
         return copy(item.hold)
      end,
      write_holdable = function(item, value)
         item.hold = copy(value)
      end,
      subscribe_created = function(id, callback)
         world.created_hooks[id] = callback
         world.hook = callback
      end,
      unsubscribe_created = function(id)
         world.created_hooks[id] = nil
         world.hook = nil
      end,
      subscribe_removed = function(id, callback)
         world.removed_hooks[id] = callback
         world.removed = callback
      end,
      unsubscribe_removed = function(id)
         world.removed_hooks[id] = nil
         world.removed = nil
      end,
      report_error = function(err)
         world.error = err
      end,
   }
   local registry = {
      texturepacks = {
         default = {
            sprites_path = "default/world.png",
            item_atlas = {
               {
                  item = "a",
                  texture = "ampoule",
                  icon_x = 0,
                  icon_y = 0,
                  icon_width = 64,
                  icon_height = 64,
                  sprite_x = 0,
                  sprite_y = 0,
                  sprite_width = 32,
                  sprite_height = 40,
               },
            },
         },
         other = {
            sprites_path = "other/world.png",
            item_atlas = {
               {
                  item = "b",
                  texture = "plain",
                  icon_x = 0,
                  icon_y = 0,
                  icon_width = 64,
                  icon_height = 64,
                  sprite_x = 0,
                  sprite_y = 0,
                  sprite_width = 20,
                  sprite_height = 20,
               },
            },
         },
      },
   }
   local appearance = {
      get = function(pack, metadata)
         if pack == "default" and metadata.texture == "ampoule" then
            return { hold_angle = 7, handle1 = { x = -3, y = -7 }, handle2 = { x = -3, y = -7 } }
         end
      end,
   }
   local app = module.new({ registry = registry, game = game, appearance = appearance })
   return app, world, prefabs, items
end

busted.describe("Применение атласа и удержания", function()
   busted.it(
      "ошибка чтения prefab возвращается как goerrors до изменений",
      function()
         local app, world = fixture()
         world.fail_enum = true
         local ok, err = app:apply({ texturepack = "default", icon_atlas_path = "result.png" })
         assert.is_nil(ok)
         assert.is_string(err:error())
         assert.are.equal(0, world.writes)
      end
   )
   busted.it("снимает все оригиналы до изменения общих Sprite", function()
      local app, _, prefabs = fixture()
      prefabs[2].visual = prefabs[1].visual
      app.game.write_sprites = function(prefab, value)
         for key in pairs(prefab.visual) do
            prefab.visual[key] = nil
         end
         for key, item in pairs(copy(value)) do
            prefab.visual[key] = item
         end
      end
      assert.is_true(app:apply({ texturepack = "default", icon_atlas_path = "result.png" }))
      assert.is_true(app:stop())
      assert.are.same({ original = "a" }, prefabs[1].visual)
      assert.are.same({ original = "a" }, prefabs[2].visual)
   end)
   busted.it(
      "обновляет базовый prefab, вариант и живые/будущие предметы",
      function()
         local app, world, prefabs, items = fixture()
         assert.is_true(app:apply({ texturepack = "default", icon_atlas_path = "composed.png" }))
         assert.are.equal("composed.png", prefabs[1].visual.icon.path)
         assert.are.equal("composed.png", prefabs[2].visual.icon.path)
         assert.are.equal("default/world.png", prefabs[1].visual.world.path)
         assert.are.equal(7, items[1].hold.hold_angle)
         local future = { id = "variant", hold = { hold_angle = 3 } }
         world.hook(future)
         assert.are.equal(7, future.hold.hold_angle)
         app:stop()
         assert.are.same({ original = "a" }, prefabs[1].visual)
         assert.are.equal(1, items[1].hold.hold_angle)
         assert.are.equal(3, future.hold.hold_angle)
         assert.is_nil(world.hook)
      end
   )
   busted.it("восстанавливает A-only prefab и holdable при смене набора", function()
      local app, _, prefabs, items = fixture()
      app:apply({ texturepack = "default", icon_atlas_path = "a.png" })
      assert.is_true(app:apply({ texturepack = "other", icon_atlas_path = "b.png" }))
      assert.are.same({ original = "a" }, prefabs[1].visual)
      assert.are.same({ original = "variant" }, prefabs[2].visual)
      assert.are.equal("b.png", prefabs[3].visual.icon.path)
      assert.are.equal(1, items[1].hold.hold_angle)
      app:stop()
   end)
   busted.it(
      "откатывает частичный отказ к предыдущему применённому виду",
      function()
         local app, world, prefabs, items = fixture()
         app:apply({ texturepack = "default", icon_atlas_path = "a.png" })
         local before = copy(prefabs)
         world.fail_at = world.writes + 2
         local ok, err = app:apply({ texturepack = "other", icon_atlas_path = "b.png" })
         assert.is_nil(ok)
         assert.is_string(err:error())
         assert.are.same(before, prefabs)
         assert.are.equal(7, items[1].hold.hold_angle)
         app:stop()
      end
   )
end)

busted.describe("Срок жизни снимков удержания", function()
   busted.it(
      "освобождает 1000 удалённых предметов через callback без Apply",
      function()
         local app, world = fixture()
         assert.is_true(app:apply({ texturepack = "default", icon_atlas_path = "result.png" }))
         assert.is_function(world.removed)
         local references = setmetatable({}, { __mode = "v" })
         for i = 1, 1000 do
            local item = { id = "a", hold = { hold_angle = i } }
            references[i] = item
            world.hook(item)
            world.removed(item)
            world.removed(item)
         end
         collectgarbage("collect")
         assert.is_nil(next(references))
         local count = 0
         for _ in pairs(app.original_holdables) do
            count = count + 1
         end
         assert.are.equal(2, count)
         assert.is_true(app:stop())
      end
   )
   busted.it(
      "stop восстанавливает живые предметы и снимает только обе свои подписки",
      function()
         local app, world, _, items = fixture()
         assert.is_true(app:apply({ texturepack = "default", icon_atlas_path = "result.png" }))
         assert.is_function(world.removed)
         assert.is_true(app:stop())
         assert.are.equal(1, items[1].hold.hold_angle)
         assert.are.same({ foreign = true }, world.created_hooks)
         assert.are.same({ foreign = true }, world.removed_hooks)
         assert.is_nil(next(app.original_holdables))
      end
   )
end)

busted.describe("Завершающая очистка application", function()
   busted.it(
      "сломанный Sprite не мешает вернуть здоровые prefab и живые holdable",
      function()
         local app, world, prefabs, items = fixture()
         assert.is_true(app:apply({ texturepack = "default", icon_atlas_path = "modded.png" }))
         local write_sprites = app.game.write_sprites
         app.game.write_sprites = function(prefab, value)
            if prefab.id == "a" then
               error("missing original sprite a")
            end
            write_sprites(prefab, value)
         end
         local ok, err = app:stop()
         assert.is_nil(ok)
         assert.matches("missing original sprite a", err:error(), 1, true)
         assert.are.same({ original = "variant" }, prefabs[2].visual)
         assert.are.equal(1, items[1].hold.hold_angle)
         assert.are.equal(2, items[2].hold.hold_angle)
         assert.are.same({ foreign = true }, world.created_hooks)
         assert.are.same({ foreign = true }, world.removed_hooks)
      end
   )

   busted.it(
      "ошибка одного holdable не откатывает уже возвращённые Sprite и другие holdable",
      function()
         local app, _, prefabs, items = fixture()
         assert.is_true(app:apply({ texturepack = "default", icon_atlas_path = "modded.png" }))
         local write_holdable = app.game.write_holdable
         app.game.write_holdable = function(item, value)
            if item == items[1] then
               error("missing holdable a")
            end
            write_holdable(item, value)
         end
         local ok, err = app:stop()
         assert.is_nil(ok)
         assert.matches("missing holdable a", err:error(), 1, true)
         assert.are.same({ original = "a" }, prefabs[1].visual)
         assert.are.same({ original = "variant" }, prefabs[2].visual)
         assert.are.equal(2, items[2].hold.hold_angle)
      end
   )

   busted.it(
      "ошибка created unsubscribe не мешает removed unsubscribe и выключает оставшийся callback",
      function()
         local app, world = fixture()
         assert.is_true(app:apply({ texturepack = "default", icon_atlas_path = "modded.png" }))
         local unsubscribe_created = app.game.unsubscribe_created
         app.game.unsubscribe_created = function()
            error("created unsubscribe failed")
         end
         local returned, ok, err = pcall(app.stop, app)
         assert.is_true(returned)
         assert.is_nil(ok)
         assert.matches("created unsubscribe failed", err:error(), 1, true)
         assert.are.same({ foreign = true }, world.removed_hooks)
         local future = { id = "a", hold = { hold_angle = 123 } }
         world.hook(future)
         assert.are.equal(123, future.hold.hold_angle)
         app.game.unsubscribe_created = unsubscribe_created
         assert.is_true(app:stop())
         assert.are.same({ foreign = true }, world.created_hooks)
      end
   )

   busted.it(
      "собирает ошибки ресурсов и обеих отписок и позволяет повторить неудачную очистку",
      function()
         local app, world, prefabs, items = fixture()
         assert.is_true(app:apply({ texturepack = "default", icon_atlas_path = "modded.png" }))
         local write_sprites, write_holdable = app.game.write_sprites, app.game.write_holdable
         local unsubscribe_created, unsubscribe_removed = app.game.unsubscribe_created, app.game.unsubscribe_removed
         app.game.write_sprites = function()
            error("sprite cleanup failed")
         end
         app.game.write_holdable = function()
            error("holdable cleanup failed")
         end
         local attempts = {}
         app.game.unsubscribe_created = function()
            attempts.created = true
            error("created cleanup failed")
         end
         app.game.unsubscribe_removed = function()
            attempts.removed = true
            error("removed cleanup failed")
         end
         local returned, ok, err = pcall(app.stop, app)
         assert.is_true(returned)
         assert.is_nil(ok)
         assert.are.same({ created = true, removed = true }, attempts)
         for _, reason in ipairs({
            "sprite cleanup failed",
            "holdable cleanup failed",
            "created cleanup failed",
            "removed cleanup failed",
         }) do
            assert.matches(reason, err:error(), 1, true)
         end
         app.game.write_sprites, app.game.write_holdable = write_sprites, write_holdable
         app.game.unsubscribe_created, app.game.unsubscribe_removed = unsubscribe_created, unsubscribe_removed
         assert.is_true(app:stop())
         assert.are.same({ original = "a" }, prefabs[1].visual)
         assert.are.same({ original = "variant" }, prefabs[2].visual)
         assert.are.equal(1, items[1].hold.hold_angle)
         assert.are.equal(2, items[2].hold.hold_angle)
         assert.are.same({ foreign = true }, world.created_hooks)
         assert.are.same({ foreign = true }, world.removed_hooks)
      end
   )
end)
