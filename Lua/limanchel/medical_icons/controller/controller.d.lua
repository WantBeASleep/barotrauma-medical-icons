---@meta limanchel.medical_icons.controller.controller
---@class medical_icons.Controller
---@field start fun(self: medical_icons.Controller): medical_icons.domain.Settings, goerrors.Error?
---@field get_accepted fun(self: medical_icons.Controller): medical_icons.domain.Settings
---@field apply fun(self: medical_icons.Controller,value: medical_icons.domain.Settings): boolean?,goerrors.Error?
---@field stop fun(self: medical_icons.Controller): boolean?,goerrors.Error?
---@class medical_icons.ControllerOptions
---@field registry medical_icons.Registry
---@field settings medical_icons.domain.SettingsStore
---@field composer medical_icons.composition.Composer
---@field applicator medical_icons.Application
---@class medical_icons.ControllerModule
---@field new fun(options: medical_icons.ControllerOptions): medical_icons.Controller
local controller = {}
return controller
