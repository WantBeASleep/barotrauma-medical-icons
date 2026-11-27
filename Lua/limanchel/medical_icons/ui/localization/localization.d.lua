---@meta limanchel.medical_icons.ui.localization.localization
---@class medical_icons.ui.Text
---@field get fun(self: medical_icons.ui.Text, key: string, values?: table<string, string|number>): string Прочитать ключ medicalicons.ui.* и подставить значения без изменения языка игры.
---@class medical_icons.ui.LocalizationModule
---@field new fun(get_text: fun(key: string): any): medical_icons.ui.Text Поставщик возвращает строку или штатный LocalizedString.
local localization = {}
return localization
