local busted = require("busted")
local assert = require("luassert")

local function choose(items, count, random_index)
   local loaded, samples = pcall(require, "limanchel.medical_icons.ui.samples.samples")
   assert.is_true(loaded, tostring(samples))
   return samples.choose(items, count, random_index)
end

busted.describe("Случайные образцы", function()
   busted.it("выбирает без повторов и не меняет каталог", function()
      local items = { "a", "b", "c", "d", "e", "f" }
      assert.are.same(
         { "f", "a", "b", "c", "d" },
         choose(items, 5, function(_, high)
            return high
         end)
      )
      assert.are.same({ "a", "b", "c", "d", "e", "f" }, items)
   end)

   for count = 0, 4 do
      busted.it(
         "возвращает доступные предметы при размере каталога " .. count,
         function()
            local items = {}
            for index = 1, count do
               items[index] = "item" .. index
            end
            assert.are.same(
               items,
               choose(items, 5, function(low)
                  return low
               end)
            )
         end
      )
   end

   busted.it(
      "результат зависит от генератора, без глобального randomseed",
      function()
         local items = { "a", "b", "c" }
         assert.are.same(
            { "a", "b" },
            choose(items, 2, function(low)
               return low
            end)
         )
         assert.are.same(
            { "c", "a" },
            choose(items, 2, function(_, high)
               return high
            end)
         )
      end
   )
end)
