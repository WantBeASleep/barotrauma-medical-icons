-- Холодный запуск с config savepath="RelativeSave"; реальные Apply и C# I/O.
local app = assert(MEDICAL_ICONS_DEV_APP, "Нужен --capture-app")
assert(app.started and not app.startup_warning, "Startup относительного SavePath не завершён")
assert(
   LuaUserData.IsRegistered("Limanchel.Pkg.Filestore.V0_1_0.FileBackend"),
   "Не экспортирован C# backend filestore"
)
local files = LuaUserData.CreateStatic("Limanchel.Pkg.Filestore.V0_1_0.FileBackend")
local root = assert(MEDICAL_ICONS_DEV_RUNTIME, "Нужен request probe")
local folder = files.GetFullPath(Game.SaveFolder)
local function normalized(path)
   return path:gsub("\\", "/"):lower()
end
assert(normalized(folder) == normalized(root .. "/RelativeSave"), "Неверно разрешён RelativeSave")
local controller = app.services.controller
assert(controller.artifact, "Startup не создал artifact")
assert(
   normalized(controller.artifact.icon_atlas_path):sub(1, #normalized(folder) + 1) == normalized(folder) .. "/",
   "Startup atlas вне RelativeSave"
)
app:open()
app.window.tree:get("texturepack").SelectItem("vanilla")
local button = app.window.tree:get("apply")
assert(button.OnClicked.Invoke(button, button.UserData), "Apply handler отказал")
assert(controller:get_accepted().texturepack == "vanilla", "Apply не принят")
local path = folder .. "/ModFiles/medical-icons/settings.json"
local persisted = json.parse(assert(files.Read(path), "Файл настроек не создан"))
assert(persisted.texturepack == "vanilla", "Сохранён другой texturepack")
assert(
   LuaUserData.CreateStatic("MedicalIcons.V21.Images.ImageBackend").Exists(controller.artifact.icon_atlas_path),
   "PNG artifact не создан"
)
local result = {
   save_path = folder,
   path = path,
   atlas_path = controller.artifact.icon_atlas_path,
   startup = true,
   apply = true,
   persisted = true,
}
File.Write("LocalMods/medical-icons/dev-relative-save.json", json.serialize(result))
print("MEDICAL_ICONS_DEV_RELATIVE_SAVE_OK " .. json.serialize(result))
