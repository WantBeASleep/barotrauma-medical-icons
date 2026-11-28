-- Native observer доказывает событие после stop; callback приложения уже не должен работать.
local state = assert(MEDICAL_ICONS_DEV_REMOVAL, "Сначала removal_stop")
assert(
   state.alive.Removed and state.observed[state.alive],
   "Контрольное событие не выполнено"
)
local unsubscribed = state.application.original_holdables[state.alive] == state.marker
state.application.original_holdables[state.alive] = nil
Hook.Remove("item.removed", "medical-icons-dev.removal-observer")
MEDICAL_ICONS_DEV_APP:start()
assert(unsubscribed, "Remove hook приложения остался после stop")
local result = {
   spawned_removed = #state.items,
   baseline = state.baseline,
   after = state.after,
   strong_refs_released = true,
   removed_hook_unsubscribed = true,
}
File.Write("LocalMods/medical-icons/dev-removal.json", json.serialize(result))
MEDICAL_ICONS_DEV_REMOVAL = nil
print("MEDICAL_ICONS_DEV_REMOVAL_OK " .. json.serialize(result))
