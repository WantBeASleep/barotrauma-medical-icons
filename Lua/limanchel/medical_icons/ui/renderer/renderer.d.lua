---@meta limanchel.medical_icons.ui.renderer.renderer
---@class medical_icons.ui.PreviewSurface
---@field Draw fun(batch: any, x: integer, y: integer) Один draw в масштабе 1:1.
---@field Dispose fun() Освобождение собственной GPU-текстуры; повторный вызов допустим.
---@class medical_icons.ui.PreviewEngine
---@field Create fun(request_json: string, width: integer, height: integer): medical_icons.ui.PreviewSurface
---@field Dispose fun() Освобождает все оставшиеся поверхности и CPU-кэш.
---@class medical_icons.ui.GraphicsApi
---@field create_renderer fun(): medical_icons.ui.PreviewEngine
---@field encode_json fun(value: table): string
---@class medical_icons.ui.Painter
---@field draw fun(self: medical_icons.ui.Painter, sprite_batch: any, component: any, draw_data: medical_icons.composition.IconPlan?, display_scale: number) Собирает при смене данных/размера, рисует одну готовую текстуру.
---@field clear_cache fun(self: medical_icons.ui.Painter) Освобождает GPU-кэш при закрытии окна; повторный вызов допустим.
---@field dispose fun(self: medical_icons.ui.Painter) Освобождает GPU и CPU ресурсы; повторный вызов допустим.
---@class medical_icons.ui.RendererModule
---@field new fun(registry: medical_icons.Registry, api?: medical_icons.ui.GraphicsApi): medical_icons.ui.Painter По умолчанию регистрирует собственные клиентские C# типы.
local renderer = {}
return renderer
