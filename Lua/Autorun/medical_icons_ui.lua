local mod_path = ...
if not CLIENT then
   return
end

local ok, detail = pcall(function()
   local runtime = require("limanchel.medical_icons.ui.runtime.runtime")
   local app = runtime.new({ mod_path = mod_path })
   app:start()
end)
if not ok then
   error("[MedicalIcons][2.1] Ошибка запуска: " .. tostring(detail), 0)
end
