---@meta

---@class file.Dependencies
---@field errors errors.Lib

---@class file.Error
---@field path_required string
---@field open_failed string
---@field read_failed string
---@field close_failed string

---@class file.Lib
---@field ERROR file.Error
---@field read_all fun(path: string): string
