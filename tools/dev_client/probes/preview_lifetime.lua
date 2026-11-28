-- Настоящие GPU surfaces после отрисовки и закрытия окна.
local window = assert(MEDICAL_ICONS_DEV_VIEW, "Сначала ui_callbacks и несколько Draw")
local painter = window.painter
local before = painter.engine.LiveSurfaceCount
assert(before > 0 and before <= 6, "Нарушен лимит GPU surfaces")
window:close()
local after = painter.engine.LiveSurfaceCount
assert(after == 0 and #painter.entries == 0, "Закрытие окна удерживает GPU surfaces")
local result = { before = before, after = after, maximum = 6 }
File.Write("LocalMods/medical-icons/dev-preview-lifetime.json", json.serialize(result))
print("MEDICAL_ICONS_DEV_PREVIEW_LIFETIME_OK " .. json.serialize(result))
