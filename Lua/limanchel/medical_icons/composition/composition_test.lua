local busted = require("busted")
local assert = require("luassert")
local errors = require("limanchel.pkg.goerrors.v0_1_0.goerrors")

local function fixture(backend)
   local registry = {
      texturepacks = {
         base = {
            icons_path = "base.png",
            sprites_path = "sprites.png",
            item_atlas = {
               {
                  item = "a",
                  texture = "ampoule",
                  sprite_x = 0,
                  sprite_y = 0,
                  sprite_width = 10,
                  sprite_height = 12,
                  icon_x = 10,
                  icon_y = 20,
                  icon_width = 10,
                  icon_height = 12,
               },
               {
                  item = "unbound",
                  texture = "ampoule",
                  sprite_x = 0,
                  sprite_y = 0,
                  sprite_width = 10,
                  sprite_height = 12,
                  icon_x = 20,
                  icon_y = 20,
                  icon_width = 10,
                  icon_height = 12,
               },
            },
         },
      },
      overlaypacks = {
         label = {
            atlas_path = "label.png",
            overlay_atlas = {
               { overlay = "mark", x = 1, y = 2, width = 8, height = 9 },
            },
            item_overlays = { base = { { item = "a", overlay = "mark" } } },
         },
      },
   }
   local settings = {
      version = 3,
      texturepack = "base",
      overlaypacks = {
         { name = "label", x = -4, y = -99, scale = 2 },
         { name = "label", x = 99, y = 99, scale = 1 },
         { name = "label", x = 0, y = 0, scale = 0 },
      },
   }
   local composition = require("limanchel.medical_icons.composition.composition")
   return composition.new({ registry = registry, backend = backend or {}, cache_path = "cache" }), settings, registry
end

busted.describe("Композиция атласа", function()
   busted.it(
      "планирует слои в порядке настроек со строгой границей ячейки",
      function()
         local service, settings, registry = fixture()
         local plan = assert(service:plan(settings))
         assert.are.equal("base.png", plan.base_path)
         assert.are.equal(2, #plan.operations)
         assert.are.same({ x = 6, y = 14, width = 16, height = 18 }, plan.operations[1].target)
         assert.are.same({ x = 10, y = 20, width = 10, height = 12 }, plan.operations[1].clip)
         local preview =
            require("limanchel.medical_icons.composition.item_plan.item_plan").build(registry, settings, "a")
         assert.are.equal(-4, preview.overlays[1].offset_x)
         assert.are.equal(-6, preview.overlays[1].offset_y)
         assert.are.equal(2, #preview.overlays)
      end
   )
   busted.it("не замалчивает отсутствующий пак", function()
      local service, settings = fixture()
      settings.overlaypacks[1].name = "missing"
      local plan, err = service:plan(settings)
      assert.is_nil(plan)
      assert.is_string(err:error())
   end)
   busted.it(
      "кэш привязан к fingerprint и ошибки записи не дают артефакт",
      function()
         local written, signature, fail = {}, "one", false
         local backend = {
            fingerprint = function()
               return signature
            end,
            exists = function(path)
               return written[path] == true
            end,
            compose = function(_, path)
               if fail then
                  return nil, errors.new("disk")
               end
               written[path] = true
               return true
            end,
         }
         local service, settings = fixture(backend)
         local first = assert(service:build(settings))
         assert.are.equal("cache/one.png", first.icon_atlas_path)
         fail = true
         assert.are.same(first, service:build(settings))
         signature = "two"
         local artifact, err = service:build(settings)
         assert.is_nil(artifact)
         assert.are.equal("disk", err:error())
      end
   )
   busted.it("возвращает ошибку хеширования", function()
      local service, settings = fixture({
         fingerprint = function()
            return nil, errors.new("read")
         end,
      })
      local artifact, err = service:build(settings)
      assert.is_nil(artifact)
      assert.are.equal("read", err:error())
   end)
end)

busted.describe("Повреждённая ссылка в плане", function()
   busted.it(
      "отсутствующие метаданные существующей привязки дают ошибку вместо пустого успеха",
      function()
         local service, settings, registry = fixture()
         registry.overlaypacks.label.overlay_atlas = {}
         local plan, err = service:plan(settings)
         assert.is_nil(plan)
         assert.is_string(err:error())
      end
   )
   busted.it(
      "неизвестный предмет существующей привязки даёт ошибку",
      function()
         local service, settings, registry = fixture()
         registry.overlaypacks.label.item_overlays.base[1].item = "missing"
         local plan, err = service:plan(settings)
         assert.is_nil(plan)
         assert.is_string(err:error())
      end
   )
end)

busted.describe("Проверка внедрённого каталога", function()
   busted.it(
      "отвергает привязку неизвестного текстурпака до планирования",
      function()
         local service, settings, registry = fixture()
         registry.overlaypacks.label.item_overlays.absent = {}
         local plan, err = service:plan(settings)
         assert.is_nil(plan)
         assert.is_string(err:error())
      end
   )
   busted.it("отсутствующий mapping-файл законно пропускает метки", function()
      local service, settings, registry = fixture()
      registry.overlaypacks.label.item_overlays.base = nil
      local plan = assert(service:plan(settings))
      assert.are.same({}, plan.operations)
   end)
end)
