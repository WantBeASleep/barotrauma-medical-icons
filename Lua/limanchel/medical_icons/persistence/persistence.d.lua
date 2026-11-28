---@meta limanchel.medical_icons.persistence.persistence
---@class medical_icons.persistence.Options
---@field save_path string
---@field default_save_path string
---@field api? {Read: fun(path:string):string?, WriteAtomic:fun(path:string,text:string):boolean}
---@class medical_icons.persistence.Module
---@field new fun(options:medical_icons.persistence.Options):filestore.Lib Хранилище только ключа medical-icons/settings.json; добавляет ModFiles/ к файловому ключу, стандартный профиль использует filestore.
---@field legacy_reader fun(options:medical_icons.persistence.Options):fun():string?,goerrors.Error? Читает старые файлы без записи.
local persistence = {}
return persistence
