---@meta limanchel.medical_icons.application.application
---@class medical_icons.Artifact
---@field texturepack string
---@field icon_atlas_path string
---@field signature string?
---@class medical_icons.Application
---@field apply fun(self: medical_icons.Application, artifact: medical_icons.Artifact): boolean?, goerrors.Error?
---@field restore fun(self: medical_icons.Application): boolean?, goerrors.Error? Транзакционное восстановление с откатом при отказе.
---@field stop fun(self: medical_icons.Application): boolean?, goerrors.Error? Независимая очистка всех снимков и обеих подписок; ошибки объединяются, успешное не откатывается. Повторный вызов повторяет неудавшиеся операции.
---@class medical_icons.ApplicationOptions
---@field registry medical_icons.Registry
---@field game medical_icons.GameAdapter
---@field appearance medical_icons.AppearanceModule
---@class medical_icons.ApplicationModule
---@field new fun(options: medical_icons.ApplicationOptions): medical_icons.Application
local application = {}
return application
