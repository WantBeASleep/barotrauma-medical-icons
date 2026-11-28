-- Проверка настоящего входа в меню без захвата app и без ввода ОС.
local gui = LuaUserData.CreateStatic("Barotrauma.GUI")
local console = LuaUserData.CreateStatic("Barotrauma.DebugConsole")
local packages = LuaUserData.CreateStatic("Barotrauma.ContentPackageManager")
local game_settings = LuaUserData.CreateStatic("Barotrauma.GameSettings")
local names = {}
for package in packages.EnabledPackages.Regular do
   names[#names + 1] = tostring(package.Name)
end
assert(#names == 2, "Ожидались только LuaCs и Medical Icons")
assert(
   string.find(Game.SaveFolder, "/barotrauma-harness/", 1, true)
      or string.find(Game.SaveFolder, "\\barotrauma-harness\\", 1, true),
   "Профиль не изолирован"
)
if not gui.PauseMenuOpen then
   gui.TogglePauseMenu()
end
local entry
for component in gui.PauseMenu.GetAllChildren() do
   if tostring(component.UserData) == "MedicalIconsMenuButton" then
      assert(not entry, "Дублирующий вход Medical Icons")
      entry = component
   end
end
assert(entry, "Нет кнопки Medical Icons в настоящем Esc")
entry.OnClicked.Invoke(entry, entry.UserData)
console.IsOpen = false
local marker = tostring(game_settings.CurrentConfig.Language) .. ":" .. Game.SaveFolder
File.Write(Game.SaveFolder .. "/ModFiles/harness-marker.txt", marker)
return {
   language = tostring(game_settings.CurrentConfig.Language),
   packages = names,
   save_folder = Game.SaveFolder,
   menu_open = gui.PauseMenuOpen,
   marker = marker,
}
