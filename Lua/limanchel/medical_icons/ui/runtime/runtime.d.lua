---@meta limanchel.medical_icons.ui.runtime.runtime
---@class medical_icons.ui.RuntimeOptions
---@field mod_path string
---@field random_index? fun(low: integer, high: integer): integer
---@field view_factory? fun(options: medical_icons.ui.WindowOptions): medical_icons.ui.Window
---@field services? table Внешняя клиентская среда; штатные регистрации, каталог, локализация и отрисовщик.
---@class medical_icons.ui.App
---@field start fun(self: medical_icons.ui.App) Подключить команду, кнопку и очистку, не открывая окно.
---@field open fun(self: medical_icons.ui.App) Открыть единственный экземпляр окна с новой выборкой образцов.
---@field close fun(self: medical_icons.ui.App) Закрыть окно и отбросить неприменённый черновик.
---@field stop fun(self: medical_icons.ui.App) Снять собственные регистрации и освободить собственные ресурсы; повторный вызов допустим.
---@class medical_icons.ui.RuntimeModule
---@field new fun(options: medical_icons.ui.RuntimeOptions): medical_icons.ui.App Конструктор не создаёт GUI.
local runtime = {}
return runtime
