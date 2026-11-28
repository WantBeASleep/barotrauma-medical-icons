local busted = require("busted")
local assert = require("luassert")
local goerrors = require("limanchel.pkg.goerrors.v0_1_0.goerrors")

local function fixture()
   local loaded, module = pcall(require, "limanchel.medical_icons.controller.controller")
   assert.is_true(loaded, tostring(module))
   local registry = { texturepacks = { default = {}, other = {} }, overlaypacks = { status_icons = {} } }
   local initial = { version = 3, texturepack = "default", overlaypacks = {} }
   local world =
      { saved = nil, active = nil, builds = 0, save_failure = false, apply_failure = false, build_failure = false }
   local store = {
      load = function()
         return initial
      end,
      save = function(_, value)
         if world.save_failure then
            return nil, goerrors.new("disk denied")
         end
         world.saved = value
         return true
      end,
   }
   local composer = {
      build = function(_, value)
         world.builds = world.builds + 1
         if world.build_failure then
            return nil, goerrors.new("image failed")
         end
         return { texturepack = value.texturepack, icon_atlas_path = value.texturepack .. ".png" }
      end,
   }
   local app = {
      apply = function(_, artifact)
         if world.apply_failure then
            return nil, goerrors.new("prefab failed")
         end
         world.active = artifact.texturepack
         return true
      end,
      restore = function()
         world.active = nil
         return true
      end,
      stop = function()
         world.active = nil
         return true
      end,
   }
   return module.new({ registry = registry, settings = store, composer = composer, applicator = app }), world, initial
end

busted.describe("Транзакция настроек и внешнего вида", function()
   busted.it(
      "при отказе записи возвращает предыдущий внешний вид и принятую копию",
      function()
         local service, world = fixture()
         service:start()
         world.save_failure = true
         local ok, err = service:apply({ version = 3, texturepack = "other", overlaypacks = {} })
         assert.is_nil(ok)
         assert.is_string(err:error())
         assert.are.equal("default", world.active)
         assert.are.equal("default", service:get_accepted().texturepack)
      end
   )
   busted.it(
      "ошибки сборки и применения не доходят до сохранения",
      function()
         local service, world = fixture()
         service:start()
         world.build_failure = true
         assert.is_nil(service:apply({ version = 3, texturepack = "other", overlaypacks = {} }))
         world.build_failure = false
         world.apply_failure = true
         assert.is_nil(service:apply({ version = 3, texturepack = "other", overlaypacks = {} }))
         assert.is_nil(world.saved)
         assert.are.equal("default", service:get_accepted().texturepack)
      end
   )
   busted.it(
      "на старте применяет без записи; принятые настройки копируются",
      function()
         local service, world, initial = fixture()
         local loaded = service:start()
         assert.are.equal("default", world.active)
         assert.is_nil(world.saved)
         loaded.texturepack = "other"
         assert.are.equal("default", service:get_accepted().texturepack)
         assert.are.equal("default", initial.texturepack)
      end
   )
   busted.it(
      "отказ сохранения откатывает атлас и не принимает черновик",
      function()
         local service, world = fixture()
         service:start()
         world.save_failure = true
         local ok, err = service:apply({ version = 3, texturepack = "other", overlaypacks = {} })
         assert.is_nil(ok)
         assert.is_string(err:error())
         assert.are.equal("default", world.active)
         assert.are.equal("default", service:get_accepted().texturepack)
      end
   )
   busted.it("отказ построения/применения не пишет настройки", function()
      local service, world = fixture()
      service:start()
      world.build_failure = true
      assert.is_nil(service:apply({ version = 3, texturepack = "other", overlaypacks = {} }))
      world.build_failure = false
      world.apply_failure = true
      assert.is_nil(service:apply({ version = 3, texturepack = "other", overlaypacks = {} }))
      assert.is_nil(world.saved)
      assert.are.equal("default", service:get_accepted().texturepack)
   end)
   busted.it(
      "успешное применение сохраняет и принимает независимую копию",
      function()
         local service, world = fixture()
         service:start()
         local value = { version = 3, texturepack = "other", overlaypacks = {} }
         assert.is_true(service:apply(value))
         value.texturepack = "default"
         assert.are.equal("other", world.active)
         assert.are.equal("other", world.saved.texturepack)
         assert.are.equal("other", service:get_accepted().texturepack)
         service:stop()
         assert.is_nil(world.active)
      end
   )
end)
