local busted = require("busted")
local assert = require("luassert")

local function subject()
   local loaded, state = pcall(require, "limanchel.medical_icons.ui.state.state")
   assert.is_true(loaded, tostring(state))
   local registry = {
      texturepack_names = { "default", "vanilla" },
      texturepacks = { default = {}, vanilla = {} },
      overlaypack_names = { "effects", "labels", "a", "b", "c", "d" },
      overlaypacks = { effects = {}, labels = {}, a = {}, b = {}, c = {}, d = {} },
   }
   local defaults = {
      version = 3,
      texturepack = "default",
      overlaypacks = {
         { name = "effects", x = 0, y = 0, scale = 1 },
      },
   }
   return state.new(registry, defaults), state
end

busted.describe("Черновик меню", function()
   busted.it(
      "сохраняет импортированные смещения и повторные слои v3",
      function()
         local _, state = subject()
         local registry = { texturepacks = { default = {} }, overlaypacks = { effects = {} } }
         local defaults = { version = 3, texturepack = "default", overlaypacks = {} }
         local saved = {
            version = 3,
            texturepack = "default",
            overlaypacks = {
               { name = "effects", x = -5, y = 90, scale = 2 },
               { name = "effects", x = 3, y = 4, scale = 1 },
            },
         }
         local session = state.new(registry, defaults, saved)
         assert.are.same(saved, session:open())
         session:set_transform(1, 2, -8, 120)
         assert.are.equal(-8, session:get_draft().overlaypacks[1].x)
         assert.are.same(defaults, session:reset())
         assert.are.same(saved, session:cancel())
      end
   )
   busted.it(
      "отмена сохраняет принятые настройки и удаляет неприменённые",
      function()
         local session = subject()
         session:open()
         session:set_texturepack("vanilla")
         session:apply()
         session:set_transform(1, 2, 15, 23)
         session:cancel()
         assert.are.same({
            version = 3,
            texturepack = "vanilla",
            overlaypacks = {
               { name = "effects", scale = 1, x = 0, y = 0 },
            },
         }, session:get_draft())
      end
   )

   busted.it("сброс меняет черновик, не принятые значения", function()
      local session = subject()
      session:set_texturepack("vanilla")
      session:apply()
      assert.are.equal("default", session:reset().texturepack)
      assert.are.equal("vanilla", session:cancel().texturepack)
   end)

   busted.it("не отдаёт изменяемые ссылки на настройки", function()
      local session = subject()
      local draft = session:get_draft()
      draft.overlaypacks[1].x = 42
      assert.are.equal(0, session:get_draft().overlaypacks[1].x)
      local applied = session:apply()
      applied.texturepack = "corrupted"
      assert.are.equal("default", session:open().texturepack)
   end)

   busted.it(
      "поддерживает шесть различных наборов и повторное добавление после удаления",
      function()
         local session = subject()
         for _ = 1, 5 do
            assert.is_true(session:add_overlay())
         end
         assert.are.equal(6, #session:get_draft().overlaypacks)
         assert.is_false(session:add_overlay())
         session:remove_overlay(1)
         assert.is_true(session:add_overlay())
         assert.are.equal("effects", session:get_draft().overlaypacks[6].name)
      end
   )

   busted.it("не допускает замены набора на уже использованный", function()
      local session = subject()
      session:add_overlay()
      assert.has_error(function()
         session:set_overlay(2, "effects")
      end)
      assert.are.equal("labels", session:get_draft().overlaypacks[2].name)
   end)

   busted.it(
      "угловые положения и произвольный сдвиг сохраняют масштаб",
      function()
         local session, state = subject()
         session:set_transform(1, 1.7, 12, 15)
         assert.are.equal("custom", state.get_position(session:get_draft().overlaypacks[1]))
         session:set_position(1, "bottom-right")
         assert.are.same({ name = "effects", scale = 1.7, x = 64, y = 64 }, session:get_draft().overlaypacks[1])
         session:set_position(1, "custom")
         assert.are.equal(64, session:get_draft().overlaypacks[1].x)
      end
   )

   busted.it(
      "отклоняет неизвестные наборы и координаты вне контракта",
      function()
         local session = subject()
         assert.has_error(function()
            session:set_texturepack("absent")
         end)
         assert.has_error(function()
            session:set_transform(1, 3.1, 0, 0)
         end)
         assert.has_error(function()
            session:set_transform(1, 1, math.huge, 0)
         end)
         assert.has_error(function()
            session:set_transform(1, 1, 0.5, 0)
         end)
         session:set_transform(1, 0, 64, 0)
         assert.are.equal(0, session:get_draft().overlaypacks[1].scale)
      end
   )
end)
