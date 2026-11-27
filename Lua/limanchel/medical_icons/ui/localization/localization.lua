local localization = {}

local Text = {}
local Text_mt = { __index = Text }

function localization.new(get_text)
   assert(type(get_text) == "function", "нужен поставщик локализованных строк")
   return setmetatable({ get_text = get_text }, Text_mt)
end

function Text:get(key, values)
   local localized = self.get_text("medicalicons.ui." .. key)
   local result = type(localized) == "string" and localized or localized.Value
   assert(type(result) == "string", "локализованная строка недоступна: " .. key)
   for name, value in pairs(values or {}) do
      assert(name:match("^[%w_]+$"), "неверное имя подстановки")
      result = result:gsub("%[" .. name .. "%]", function()
         return tostring(value)
      end)
   end
   return result
end

return localization
