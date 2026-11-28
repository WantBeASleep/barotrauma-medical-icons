-- Настоящий Esc без app:open, команды medical_icons или ручного Entry.sync.
local app = MEDICAL_ICONS_DEV_APP
local function inspect()
   local result = { pause_open = GUI.PauseMenuOpen, app_started = app and app.started or false, count = 0, nodes = {} }
   if GUI.PauseMenu then
      for child in GUI.PauseMenu.GetAllChildren() do
         local button = LuaUserData.IsTargetType(child, "Barotrauma.GUIButton")
         local group = LuaUserData.IsTargetType(child, "Barotrauma.GUILayoutGroup")
         if button or group or child.UserData ~= nil then
            local node = { button = button, group = group, user_data = tostring(child.UserData) }
            if button then
               node.text = tostring(child.Text.Value)
            end
            result.nodes[#result.nodes + 1] = node
         end
         if tostring(child.UserData) == "MedicalIconsMenuButton" then
            result.count = result.count + 1
         end
      end
   end
   return result
end
local before = inspect()
assert(not GUI.PauseMenuOpen, "Сначала закройте меню паузы штатным TogglePauseMenu")
GUI.TogglePauseMenu()
Timer.Wait(function()
   local after = inspect()
   assert(after.count == 1, "Штатный Esc не создал ровно одну кнопку Medical Icons")
   local result = { before = before, after = after }
   File.Write("LocalMods/medical-icons/dev-pause-entry.json", json.serialize(result))
   print("MEDICAL_ICONS_DEV_PAUSE_ENTRY " .. json.serialize(result))
end, 50)
