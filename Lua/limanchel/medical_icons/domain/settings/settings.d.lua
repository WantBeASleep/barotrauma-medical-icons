---@meta limanchel.medical_icons.domain.settings.settings

---@class medical_icons.domain.OverlaySetting
---@field name string Имя существующего набора; повторные слои допустимы.
---@field x integer Любое конечное целое смещение.
---@field y integer Любое конечное целое смещение.
---@field scale number Конечное число от 0 до 3 включительно.

---@class medical_icons.domain.Settings
---@field version 3
---@field texturepack string? Имя существующего текстурпака; nil только у defaults пустого каталога.
---@field overlaypacks medical_icons.domain.OverlaySetting[] Плотный упорядоченный массив.

---@class medical_icons.domain.SettingsOptions
---@field registry medical_icons.ui.Registry
---@field store filestore.Lib Точечные load/save; errors.not_found распознаётся через goerrors.is.
---@field decode_json fun(content: string): any, goerrors.Error? Исключение JSON превращается в ожидаемую ошибку.
---@field encode_json fun(value: medical_icons.domain.Settings): string?, goerrors.Error? Получает независимую копию.
---@field read_legacy? fun(): string?, goerrors.Error? nil без ошибки означает отсутствие файла.

---@class medical_icons.domain.SettingsStore
---@field defaults fun(self: medical_icons.domain.SettingsStore): medical_icons.domain.Settings Независимые значения; пустой каталог оставляет texturepack=nil.
---@field load fun(self: medical_icons.domain.SettingsStore): medical_icons.domain.Settings, goerrors.Error? Предупреждение означает fallback или чтение legacy; никогда не пишет на диск.
---@field save fun(self: medical_icons.domain.SettingsStore, value: medical_icons.domain.Settings): true?, goerrors.Error? Только успешная запись возвращает true.

---@class medical_icons.domain.SettingsModule
---@field new fun(options: medical_icons.domain.SettingsOptions): medical_icons.domain.SettingsStore Неверные зависимости вызывают строковую ошибку Lua.
---@field validate fun(registry: medical_icons.ui.Registry, value: any): true?, goerrors.Error? Проверяет формат v3 и наличие паков.
---@field copy fun(value: medical_icons.domain.Settings): medical_icons.domain.Settings Копирует поля v3 и каждый слой; ожидает проверенное значение.
local settings = {}

return settings
