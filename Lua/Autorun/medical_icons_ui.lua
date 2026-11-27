local mod_path = ...
if not CLIENT then
   return
end

local runtime = require("limanchel.medical_icons.ui.runtime.runtime")
local app = runtime.new({ mod_path = mod_path })
app:start()
