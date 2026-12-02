---@meta limanchel.medical_icons.persistence.persistence
---@class medical_icons.persistence.Options
---@field save_path string
---@field default_save_path string
---@field api? {Exists:fun(path:string):boolean, Read:fun(path:string):string}
---@class medical_icons.persistence.Module
---@field new fun():filestore.Lib Хранилище только ключа medical-icons/settings.json; добавляет ModFiles/ к файловому ключу, все профили используют filestore через C#.
---@field legacy_reader fun(options:medical_icons.persistence.Options):fun():string?,goerrors.Error? Читает старые файлы без записи.
local persistence = {}
return persistence
