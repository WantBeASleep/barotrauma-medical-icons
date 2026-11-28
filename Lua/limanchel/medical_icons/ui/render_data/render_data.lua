local geometry = require("limanchel.medical_icons.geometry.geometry")
local render_data = {}

---@param entries table[]
---@param key string
---@param value string
---@return table|nil
local function find(entries, key, value)
   for _, entry in ipairs(entries) do
      if entry[key] == value then
         return entry
      end
   end
end

function render_data.build(registry, settings, item_name)
   local pack = registry.texturepacks[settings.texturepack]
   local item = pack and find(pack.item_atlas, "item", item_name)
   if not item then
      return nil
   end
   local result = {
      base = {
         atlas_path = pack.icons_path,
         x = item.icon_x,
         y = item.icon_y,
         width = item.icon_width,
         height = item.icon_height,
      },
      overlays = {},
   }
   for _, setting in ipairs(settings.overlaypacks) do
      local overlaypack = registry.overlaypacks[setting.name]
      local bindings = overlaypack and overlaypack.item_overlays[settings.texturepack]
      local binding = bindings and find(bindings, "item", item_name)
      local overlay = binding and find(overlaypack.overlay_atlas, "overlay", binding.overlay)
      local target = overlay
         and geometry.place(
            item.icon_width,
            item.icon_height,
            overlay.width,
            overlay.height,
            setting.x,
            setting.y,
            setting.scale
         )
      if target then
         result.overlays[#result.overlays + 1] = {
            atlas_path = overlaypack.atlas_path,
            x = overlay.x,
            y = overlay.y,
            width = overlay.width,
            height = overlay.height,
            scale = setting.scale,
            offset_x = target.x,
            offset_y = target.y,
            target_width = target.width,
            target_height = target.height,
         }
      end
   end
   return result
end

return render_data
