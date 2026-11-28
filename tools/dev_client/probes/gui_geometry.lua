-- Фактическая геометрия после native Update/Draw, включая ограничения RectTransform.
local window = MEDICAL_ICONS_DEV_VIEW or assert(MEDICAL_ICONS_DEV_APP, "Нужен app/view").window
local function point(value)
   return { x = value.X, y = value.Y }
end
local result = {}
for _, name in ipairs({ "apply", "cancel", "reset", "sample_1", "texturepack", "preview_item" }) do
   local component = window.tree:get(name)
   local transform = component.RectTransform
   result[name] = {
      rect = {
         x = component.Rect.X,
         y = component.Rect.Y,
         width = component.Rect.Width,
         height = component.Rect.Height,
      },
      min_size = point(transform.MinSize),
      max_size = point(transform.MaxSize),
      relative_size = point(transform.RelativeSize),
      non_scaled_size = point(transform.NonScaledSize),
      scaled_size = point(transform.ScaledSize),
   }
end
File.Write("LocalMods/medical-icons/dev-gui-geometry.json", json.serialize(result))
print("MEDICAL_ICONS_DEV_GUI_GEOMETRY " .. json.serialize(result))
