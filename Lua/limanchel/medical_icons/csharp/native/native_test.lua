local busted = require("busted")
local assert = require("luassert")
local native = require("limanchel.medical_icons.csharp.native.native")

-- selene: allow(global_usage)
busted.describe("Экспорт C# с включённым Lua sandbox", function()
   local previous
   busted.before_each(function()
      previous = _G.LuaUserData
   end)
   busted.after_each(function()
      _G.LuaUserData = previous
   end)
   busted.it(
      "использует зарегистрированный plugin descriptor без RegisterType",
      function()
         local api = {}
         _G.LuaUserData = {
            IsRegistered = function()
               return true
            end,
            CreateStatic = function()
               return api
            end,
            RegisterType = function()
               error("Sandbox запрещает повторную регистрацию")
            end,
         }
         assert.are.equal(api, native.get("MedicalIcons.V21.Images.ImageBackend"))
      end
   )
   busted.it("диагностирует отсутствие C# до вызова static API", function()
      _G.LuaUserData = {
         IsRegistered = function()
            return false
         end,
         CreateStatic = function()
            error("Не должен вызываться")
         end,
      }
      assert.has_error(function()
         native.get("MedicalIcons.V21.Images.ImageBackend")
      end, "Не загружена C#-часть Medical Icons: MedicalIcons.V21.Images.ImageBackend")
   end)
end)
