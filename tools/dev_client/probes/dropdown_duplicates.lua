-- Продолжение ui_callbacks: проверяет native SelectItem и отложенное обновление списка.
local window = assert(MEDICAL_ICONS_DEV_VIEW, "Сначала ui_callbacks")
local registry = window.registry
local occupied = registry.overlaypack_names[1]
local free = "fixture_free_overlay_with_a_very_long_localized_label"
registry.overlaypack_names[#registry.overlaypack_names + 1] = free
registry.overlaypacks[free] = registry.overlaypacks[occupied]
window:refresh()
local dropdown = window.rows[1]:get("overlay")
dropdown.SelectItem(free)
assert(window.session:get_draft().overlaypacks[1].name == free, "Свободный слой не выбран")
dropdown.SelectItem(occupied)
assert(window.session:get_draft().overlaypacks[1].name == free, "Stale choice создал новый дубль")
Timer.Wait(function()
   local names = window.dropdown_names[dropdown]
   assert(names[1] == free, "Выбранный слой отсутствует в собственном списке")
   for _, name in ipairs(names) do
      assert(
         name ~= occupied,
         "Занятый слой остался в собственном списке после callback"
      )
   end
   for index = #window.rows, 2, -1 do
      window.session:remove_overlay(index)
   end
   window:refresh()
   window.rows[1]:get("overlay").SelectItem(occupied)
   assert(
      window.session:get_draft().overlaypacks[1].name == occupied,
      "Освободившийся набор недоступен"
   )
   local result = { stale_choice_rejected = true, deferred_refresh = true, freed_choice_selected = true }
   File.Write("LocalMods/medical-icons/dev-dropdown-duplicates.json", json.serialize(result))
   print("MEDICAL_ICONS_DEV_DROPDOWN_OK " .. json.serialize(result))
end, 25)
