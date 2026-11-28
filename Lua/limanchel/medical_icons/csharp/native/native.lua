local native = {}

function native.get(name)
   assert(LuaUserData.IsRegistered(name), "Не загружена C#-часть Medical Icons: " .. name)
   local api = LuaUserData.CreateStatic(name)
   assert(api, "Недоступен C# API Medical Icons: " .. name)
   return api
end

return native
