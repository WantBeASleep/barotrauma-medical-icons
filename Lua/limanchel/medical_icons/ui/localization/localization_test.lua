local busted = require("busted")
local assert = require("luassert")

busted.describe("Локализованные подписи", function()
   busted.it(
      "форматирует цельную подпись и сохраняет проценты в подстановках",
      function()
         local loaded, localization = pcall(require, "limanchel.medical_icons.ui.localization.localization")
         assert.is_true(loaded, tostring(localization))
         local text = localization.new(function(key)
            assert.are.equal("medicalicons.ui.x_value", key)
            return "X: [value] px"
         end)
         assert.are.equal("X: 34 px", text:get("x_value", { value = 34 }))
         assert.are.equal("X: 50% px", text:get("x_value", { value = "50%" }))
      end
   )

   busted.it(
      "читает Value штатного LocalizedString без фиксации языка в модуле",
      function()
         local loaded, localization = pcall(require, "limanchel.medical_icons.ui.localization.localization")
         assert.is_true(loaded, tostring(localization))
         local current = "Cancel"
         local text = localization.new(function()
            return { Value = current }
         end)
         assert.are.equal("Cancel", text:get("cancel"))
         current = "Отмена"
         assert.are.equal("Отмена", text:get("cancel"))
      end
   )
end)
