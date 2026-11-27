---@meta limanchel.medical_icons.ui.renderer.renderer
---@class medical_icons.ui.GraphicsApi
---@field sprite fun(path: string): any Создать принадлежащий отрисовщику Sprite.
---@field vector fun(x: number, y: number): any
---@field rectangle fun(x: number, y: number, width: number, height: number): any
---@field white any
---@field zero any
---@class medical_icons.ui.Painter
---@field draw fun(self: medical_icons.ui.Painter, sprite_batch: any, component: any, draw_data: medical_icons.ui.DrawData?, display_scale: number) Рисует слои от общего начала, нулевой масштаб пропускается.
---@field dispose fun(self: medical_icons.ui.Painter) Освобождает только собственные Sprite; повторный вызов допустим.
---@class medical_icons.ui.RendererModule
---@field new fun(registry: medical_icons.ui.Registry, api?: medical_icons.ui.GraphicsApi): medical_icons.ui.Painter По умолчанию использует клиентский API игры.
local renderer = {}
return renderer
