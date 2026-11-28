-- Только настоящая кнопка Esc: прямое открытие приложения здесь запрещено.
local app = assert(MEDICAL_ICONS_DEV_APP, "Нужен --capture-app")
assert(app.started and GUI.PauseMenuOpen, "Сначала нужен штатный Esc")
local buttons = {}
for child in GUI.PauseMenu.GetAllChildren() do
   if tostring(child.UserData) == "MedicalIconsMenuButton" then
      buttons[#buttons + 1] = child
   end
end
assert(#buttons == 1, "В Esc должна быть ровно одна кнопка Medical Icons")
local before = #GUI.MessageBox.MessageBoxes
local button = buttons[1]
assert(button.OnClicked.Invoke(button, button.UserData), "Настоящая кнопка отказала")
local result = {
   count = #buttons,
   started = app.started,
   ready = app.ready,
   startup_error = app.startup_error,
   is_open = app.is_open,
   pause_open = GUI.PauseMenuOpen,
   message_boxes_before = before,
   message_boxes_after = #GUI.MessageBox.MessageBoxes,
}
if app.ready then
   assert(app.is_open, "Кнопка не открыла здоровое приложение")
else
   assert(app.startup_error and not app.is_open, "Нет ошибки недоступного ядра")
   assert(not GUI.PauseMenuOpen, "Панель Esc перекрывает сообщение ошибки")
   assert(result.message_boxes_after == before + 1, "Кнопка не показала GUI.MessageBox")
end
File.Write("LocalMods/medical-icons/dev-pause-click.json", json.serialize(result))
print("MEDICAL_ICONS_DEV_PAUSE_CLICK_OK " .. json.serialize(result))
