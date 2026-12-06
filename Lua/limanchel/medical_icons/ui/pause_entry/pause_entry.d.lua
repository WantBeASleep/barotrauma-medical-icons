---@meta limanchel.medical_icons.ui.pause_entry.pause_entry
---@class medical_icons.ui.PauseEntryAPI
---@field gui table Нативный GUI клиента.
---@field vector fun(x: number, y: number): any
---@field point fun(x:integer,y:integer):any
---@field color fun(r:integer,g:integer,b:integer):any
---@field is_type fun(value: any, type_name: string): boolean
---@field text_equals fun(left:string,right:string):boolean Нативный компаратор Identifier, поддерживающий кириллицу.
---@field resume_text fun(): string Локализованная подпись штатной кнопки продолжения.
---@class medical_icons.ui.PauseEntry
---@field api medical_icons.ui.PauseEntryAPI
---@field button any?
---@field panel_fit { panel: any, original: any, fitted: any }?
---@field sync fun(self: medical_icons.ui.PauseEntry, callback: fun()) Создать или переиспользовать свою кнопку.
---@field remove fun(self: medical_icons.ui.PauseEntry) Снять только свою кнопку.
---@class medical_icons.ui.PauseEntryModule
---@field new fun(api: medical_icons.ui.PauseEntryAPI): medical_icons.ui.PauseEntry
local pause_entry = {}
return pause_entry
