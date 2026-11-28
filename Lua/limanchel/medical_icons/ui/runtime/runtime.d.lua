---@meta limanchel.medical_icons.ui.runtime.runtime
---@class medical_icons.ui.RuntimeOptions
---@field mod_path string
---@field random_index? fun(low: integer, high: integer): integer
---@field view_factory? fun(options: medical_icons.ui.WindowOptions): medical_icons.ui.Window
---@field menu_services? medical_icons.ui.MenuServices Лёгкий клиентский вход, независимый от core.
---@field services_factory? fun(mod_path:string, menu:medical_icons.ui.MenuServices):medical_icons.Services
---@field services? medical_icons.Services Внешняя клиентская среда, controller и хранилище настроек.
---@class medical_icons.ui.App
---@field ready boolean Готовы каталог, контроллер и окно.
---@field startup_error? string Причина отказа core; оболочка остаётся доступна.
---@field start fun(self: medical_icons.ui.App) Загрузить и применить настройки, подключить команду, кнопку и очистку.
---@field open fun(self: medical_icons.ui.App) Открыть единственный экземпляр окна с новой выборкой образцов.
---@field close fun(self: medical_icons.ui.App) Закрыть окно и отбросить неприменённый черновик.
---@field stop fun(self: medical_icons.ui.App) Снять собственные регистрации и освободить собственные ресурсы; повторный вызов допустим.
---@class medical_icons.ui.RuntimeModule
---@field new fun(options: medical_icons.ui.RuntimeOptions): medical_icons.ui.App Конструктор не создаёт GUI.
local runtime = {}
return runtime
