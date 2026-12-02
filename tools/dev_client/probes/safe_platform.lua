-- Диагностика sandbox: только разрешённый Identifier и уже зарегистрированные типы.
local result = {}
LuaUserData.RegisterType("Barotrauma.Identifier")
local identifier = LuaUserData.CreateStatic("Barotrauma.Identifier")
result.identifier_ru = identifier("ПРОДОЛЖИТЬ").Equals(identifier("Продолжить"))
result.identifier_en = identifier("RESUME").Equals(identifier("Resume"))
result.identifier_different = identifier("НАСТРОЙКИ").Equals(identifier("Продолжить"))
assert(
   result.identifier_ru and result.identifier_en and not result.identifier_different,
   "Identifier сравнивает подписи неправильно"
)
local function inspect(name, action)
   local ok, value = pcall(function()
      return action(LuaUserData.CreateStatic(name))
   end)
   result[name] = { ok = ok, value = ok and value or tostring(value) }
end
inspect("MedicalIcons.V21.Images.ImageBackend", function(backend)
   local path = "LocalMods/medical-icons/CSharp/Client/Images/fixtures/base.png"
   return { exists = backend.Exists(path), dimensions = backend.GetImageDimensions(path) }
end)
inspect("Limanchel.Pkg.Filestore.V0_1_0.FileBackend", function(files)
   return files.GetFullPath("LocalMods/medical-icons")
end)
inspect("Barotrauma.SaveUtil", function(save)
   return save.DefaultSaveFolder
end)
inspect("MedicalIcons.V21.Platform.ClientPlatform", function(platform)
   return platform.DefaultSaveFolder
end)
result.registered = {}
for _, name in ipairs({
   "MedicalIcons.V21.Images.ImageBackend",
   "MedicalIcons.V21.Images.PreviewRenderer",
   "MedicalIcons.V21.Images.PreviewSurface",
   "Limanchel.Pkg.Filestore.V0_1_0.FileBackend",
   "MedicalIcons.V21.Platform.ClientPlatform",
}) do
   result.registered[name] = LuaUserData.IsRegistered(name)
end
local ok, value = pcall(function()
   return type(ToolBox.OpenFileWithShell)
end)
result.toolbox_open_member = { ok = ok, value = ok and value or tostring(value) }
File.Write("LocalMods/medical-icons/dev-safe-platform.json", json.serialize(result))
print("MEDICAL_ICONS_DEV_SAFE_PLATFORM " .. json.serialize(result))
