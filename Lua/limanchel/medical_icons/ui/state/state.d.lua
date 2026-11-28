---@meta limanchel.medical_icons.ui.state.state
---@class medical_icons.ui.Session
---@field open fun(self: medical_icons.ui.Session): medical_icons.domain.Settings Начать черновик из принятых значений.
---@field get_draft fun(self: medical_icons.ui.Session): medical_icons.domain.Settings Получить независимую копию.
---@field set_texturepack fun(self: medical_icons.ui.Session, name: string)
---@field add_overlay fun(self: medical_icons.ui.Session): boolean Добавить первый свободный набор.
---@field remove_overlay fun(self: medical_icons.ui.Session, index: integer)
---@field set_overlay fun(self: medical_icons.ui.Session, index: integer, name: string)
---@field set_position fun(self: medical_icons.ui.Session, index: integer, name: string)
---@field set_transform fun(self: medical_icons.ui.Session, index: integer, scale: number, x: integer, y: integer)
---@field apply fun(self: medical_icons.ui.Session): medical_icons.domain.Settings Принять копию в память.
---@field cancel fun(self: medical_icons.ui.Session): medical_icons.domain.Settings Отбросить черновик.
---@field reset fun(self: medical_icons.ui.Session): medical_icons.domain.Settings Сбросить только черновик.
---@class medical_icons.ui.StateModule
---@field new fun(registry: medical_icons.Registry, defaults: medical_icons.domain.Settings, accepted?: medical_icons.domain.Settings): medical_icons.ui.Session
---@field get_position fun(layer: medical_icons.domain.OverlaySetting): string Вернуть угол или custom.
local state = {}
return state
