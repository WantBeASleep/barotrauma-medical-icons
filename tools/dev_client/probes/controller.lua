-- Проверка реального app из --capture-app, без замены его сервисов.
local app = assert(MEDICAL_ICONS_DEV_APP, "Нужен sync --capture-app и перезапуск LuaCs")
assert(app.started, "app не запущен")
assert(not app.startup_warning, app.startup_warning and app.startup_warning:error())
local function same(left, right)
   if left.texturepack ~= right.texturepack or #left.overlaypacks ~= #right.overlaypacks then
      return false
   end
   for index, layer in ipairs(left.overlaypacks) do
      local other = right.overlaypacks[index]
      if layer.name ~= other.name or layer.x ~= other.x or layer.y ~= other.y or layer.scale ~= other.scale then
         return false
      end
   end
   return true
end
local function click(name)
   local button = app.window.tree:get(name)
   assert(button.OnClicked.Invoke(button, button.UserData), "Обработчик отказал: " .. name)
end
local controller = app.services.controller
local accepted = controller:get_accepted()
local mode = MEDICAL_ICONS_DEV_CONTROLLER_MODE or "cycle"
local settings_path = Game.SaveFolder .. "/ModFiles/medical-icons/settings.json"
if mode == "restart" then
   assert(File.Exists(settings_path), "Нет сохранённых настроек после рестарта")
   local persisted = json.parse(File.Read(settings_path))
   assert(same(persisted, accepted), "startup не восстановил сохранённые настройки")
   assert(
      controller.artifact and File.Exists(controller.artifact.icon_atlas_path),
      "Нет применённого кэша после рестарта"
   )
   print("MEDICAL_ICONS_DEV_RESTART_OK " .. accepted.texturepack)
else
   app:open()
   local draft = app.session:get_draft()
   if #draft.overlaypacks > 0 then
      app.session:set_transform(1, 2, 7, 9)
   end
   click("cancel")
   app:open()
   assert(same(app.session:get_draft(), accepted), "Cancel сохранил черновик")
   click("reset")
   assert(
      same(app.session:get_draft(), app.services.settings:defaults()),
      "Reset не восстановил defaults черновика"
   )
   assert(same(controller:get_accepted(), accepted), "Reset изменил принятую конфигурацию")
   if #app.session:get_draft().overlaypacks > 0 then
      app.session:set_transform(1, 1.8, 3, 5)
   end
   click("reset")
   assert(same(app.session:get_draft(), app.services.settings:defaults()), "Reset не вернул defaults")
   assert(same(controller:get_accepted(), accepted), "Reset изменил принятую конфигурацию")
   local target
   for _, name in ipairs(app.services.registry.texturepack_names) do
      if name ~= accepted.texturepack then
         target = name
         break
      end
   end
   if target then
      app.window.tree:get("texturepack").SelectItem(target)
   end
   if #app.session:get_draft().overlaypacks > 0 then
      local slider = app.window.rows[1]:get("scale")
      slider.BarScrollValue = 1.5
      assert(slider.OnMoved.Invoke(slider, 0.5))
   end
   local desired = app.session:get_draft()
   click("apply")
   assert(same(controller:get_accepted(), desired), "Apply не принял настройки")
   assert(File.Exists(settings_path), "Apply не создал settings.json")
   local persisted = json.parse(File.Read(settings_path))
   assert(same(persisted, desired), "Файл отличается от принятой конфигурации")
   assert(
      controller.artifact and File.Exists(controller.artifact.icon_atlas_path),
      "Не создан применённый atlas"
   )
   local first_signature = controller.artifact.signature
   click("apply")
   assert(controller.artifact.signature == first_signature, "Повторный Apply изменил cache signature")
   local result = {
      mode = mode,
      texturepack = desired.texturepack,
      signature = first_signature,
      settings_path = settings_path,
      cancel = true,
      reset = true,
      apply = true,
      repeated_apply = true,
   }
   File.Write("LocalMods/medical-icons/dev-controller.json", json.serialize(result))
   print("MEDICAL_ICONS_DEV_CONTROLLER_OK " .. json.serialize(result))
end
