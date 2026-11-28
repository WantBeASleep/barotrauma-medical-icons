---@meta limanchel.medical_icons.services.services
---@class medical_icons.Services
---@field registry medical_icons.Registry
---@field settings medical_icons.domain.SettingsStore
---@field controller medical_icons.Controller
---@field painter medical_icons.ui.Painter
---@field text medical_icons.ui.Text
---@field log fun(level:string,message:string)
---@field notify fun(message:string)
---@field open_url fun(url:string)
---@class medical_icons.ServicesModule
---@field new fun(mod_path:string, menu?:medical_icons.ui.MenuServices):medical_icons.Services Создаёт клиентские адаптеры; require безопасен без игры.
local services = {}
return services
