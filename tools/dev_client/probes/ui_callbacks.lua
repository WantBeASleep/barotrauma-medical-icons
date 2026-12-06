-- Нативная GUI-фикстура: отдельное окно с настоящими обработчиками view.
local mod_path = "LocalMods/medical-icons"
if MEDICAL_ICONS_DEV_VIEW then
   MEDICAL_ICONS_DEV_VIEW:close()
end
if not GUI.PauseMenuOpen then
   GUI.TogglePauseMenu()
end
local registry = require("limanchel.medical_icons.catalog.catalog")
   .new({
      mod_path = mod_path,
      read_text = function(path)
         return File.Exists(path) and File.Read(path) or nil
      end,
      decode_json = json.parse,
   })
   :load()
local initial = { version = 3, texturepack = registry.texturepack_names[1], overlaypacks = {} }
local overlay = registry.overlaypack_names[1]
if overlay then
   for index = 1, 6 do
      initial.overlaypacks[index] = { name = overlay, x = 0, y = 0, scale = 1 }
   end
end
local session = require("limanchel.medical_icons.ui.state.state").new(registry, initial)
local painter = require("limanchel.medical_icons.ui.renderer.renderer").new(registry)
local text_manager = LuaUserData.CreateStatic("Barotrauma.TextManager")
local text = require("limanchel.medical_icons.ui.localization.localization").new(function(key)
   return text_manager.Get(key)
end)
if MEDICAL_ICONS_DEV_LONG_LABELS then
   local original_get = text.get
   function text:get(key, values)
      local value = original_get(self, key, values)
      if key == "subtitle" or key == "workshop_title" or key == "support_hint" then
         return value .. " / " .. value .. " / " .. value
      end
      return value
   end
end
local pack = registry.texturepacks[initial.texturepack]
local preview = { item = pack.item_atlas[1].item, samples = {} }
for index = 1, math.min(5, #pack.item_atlas) do
   preview.samples[index] = pack.item_atlas[index].item
end
local calls = { apply = 0, cancel = 0, reset = 0, select_item = 0 }
local window
local callbacks = {
   apply = function()
      calls.apply = calls.apply + 1
   end,
   cancel = function()
      calls.cancel = calls.cancel + 1
   end,
   reset = function()
      calls.reset = calls.reset + 1
   end,
   workshop = function() end,
   discussion = function() end,
   texturepack_changed = function() end,
   select_item = function(name)
      calls.select_item = calls.select_item + 1
      preview.item = name
      window:refresh_preview()
   end,
}
window = require("limanchel.medical_icons.ui.view.view").new({
   mod_path = mod_path,
   registry = registry,
   session = session,
   painter = painter,
   text = text,
   preview = preview,
   callbacks = callbacks,
})
window:open(GUI.PauseMenu.RectTransform)
MEDICAL_ICONS_DEV_VIEW = window
local function click(name)
   local component = window.tree:get(name)
   assert(component.OnClicked.Invoke(component, component.UserData), "Обработчик отказал: " .. name)
end
for _, name in ipairs({ "apply", "cancel", "reset", "sample_1" }) do
   click(name)
end
assert(
   calls.apply == 1 and calls.cancel == 1 and calls.reset == 1 and calls.select_item >= 1,
   "Native callbacks не вызваны"
)
if #window.rows > 0 then
   local row = window.rows[1]
   row:get("scale").BarScrollValue = 2
   assert(row:get("scale").OnMoved.Invoke(row:get("scale"), 0.5))
   assert(session:get_draft().overlaypacks[1].scale == 2, "Ползунок не изменил scale")
   row:get("position").SelectItem("bottom-right")
   assert(session:get_draft().overlaypacks[1].x == 64, "Выбор угла не изменил координату")
end
window.tree:get("overlay_list").BarScroll = 1
local layout = {
   footer_height = window.tree:get("apply").Rect.Height,
   sample_height = window.tree:get("sample_1").Rect.Height,
   dropdown_height = window.tree:get("texturepack").Rect.Height,
}
local function fits_between(id, parent, next_id)
   local rect = window.tree:get(id).Rect
   local bounds = window.tree:get(parent).Rect
   assert(
      rect.Height > 0 and rect.Y >= bounds.Y and rect.Bottom <= bounds.Bottom,
      "Выход за границы: " .. id
   )
   assert(rect.Bottom <= window.tree:get(next_id).Rect.Y, "Перекрытие: " .. id .. " и " .. next_id)
end
fits_between("apply", "actions", "feedback")
fits_between("sample_1", "sample_strip", "sample_hint")
fits_between("texturepack", "texture_content", "support_hint")
local result = {
   calls = calls,
   layers = #window.rows,
   scroll = window.tree:get("overlay_list").BarScroll,
   layout = layout,
   long_labels = MEDICAL_ICONS_DEV_LONG_LABELS == true,
}
File.Write(mod_path .. "/dev-ui-callbacks.json", json.serialize(result))
print("MEDICAL_ICONS_DEV_UI_CALLBACKS " .. json.serialize(result))
