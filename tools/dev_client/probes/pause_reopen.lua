-- Закрытие и повторный Esc только через штатный TogglePauseMenu.
local app = assert(MEDICAL_ICONS_DEV_APP, "Нужен --capture-app")
-- Показ ошибки может штатно закрыть Esc; здоровое окно закрываем здесь.
if GUI.PauseMenuOpen then
   GUI.TogglePauseMenu()
end
assert(not GUI.PauseMenuOpen and not app.is_open, "Закрытие Esc не закрыло приложение")
GUI.TogglePauseMenu()
Timer.Wait(function()
   local count = 0
   for child in GUI.PauseMenu.GetAllChildren() do
      if tostring(child.UserData) == "MedicalIconsMenuButton" then
         count = count + 1
      end
   end
   assert(count == 1, "Повторный Esc потерял или продублировал кнопку")
   local result = { count = count, started = app.started, ready = app.ready, is_open = app.is_open }
   File.Write("LocalMods/medical-icons/dev-pause-reopen.json", json.serialize(result))
   print("MEDICAL_ICONS_DEV_PAUSE_REOPEN_OK " .. json.serialize(result))
end, 50)
