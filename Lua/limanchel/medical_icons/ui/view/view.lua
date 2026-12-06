local view = {}
local ui_schema = require("limanchel.pkg.ui_schema.v0_1_0.ui_schema")
local state = require("limanchel.medical_icons.ui.state.state")
local item_plan = require("limanchel.medical_icons.composition.item_plan.item_plan")

local Window = {}
local Window_mt = { __index = Window }
local position_names = { "top-left", "top-right", "bottom-left", "bottom-right", "custom" }
local static_keys = {
   "title",
   "subtitle",
   "workshop_title",
   "workshop_hint",
   "workshop",
   "texturepack",
   "support_hint",
   "discussion",
   "overlays",
   "add",
   "layer_pack",
   "layer_position",
   "remove",
   "preview",
   "sample_hint",
   "apply",
   "cancel",
   "reset",
}

---@param tree ui_schema.View
local function dispose(tree)
   local ok, err = tree:dispose()
   if not ok then
      error(err:error(), 0)
   end
end

---@param self medical_icons.ui.Window
---@param name string
---@param parent any
---@param resources table
---@return ui_schema.View
local function build(self, name, parent, resources)
   local tree, err = self.builder:build(self.document, name, parent, { resources = resources })
   if not tree then
      error(err:error(), 0)
   end
   return tree
end

---@param text_block any
local function fit_dropdown_text(text_block)
   text_block.AutoScaleHorizontal = true
   text_block.AutoScaleVertical = true
end

---@param self medical_icons.ui.Window
---@param component any
local function configure_dropdown(self, component)
   local gui = self.environment.gui
   local button = component.Button
   local minimum = self.environment.point(0, 0)
   local maximum = self.environment.point(100000, math.max(26, math.floor(32 * gui.Scale)))
   -- Нативный стиль задаёт фиксированную высоту списку, кнопке и её фону.
   for _, element in ipairs({ component, button, button.Frame }) do
      element.RectTransform.MinSize = minimum
      element.RectTransform.MaxSize = maximum
   end
   fit_dropdown_text(button.TextBlock)
   component.OnDropped = function()
      local canvas = gui.Canvas.Instance.Rect
      local rect = component.Rect
      local above = rect.Y - canvas.Y
      local below = canvas.Y + canvas.Height - rect.Y - rect.Height
      local list = component.ListBox
      local rows = math.min(8, #self.dropdown_names[component])
      local desired = rect.Height * rows
         + list.Spacing * math.max(0, rows - 1)
         + math.ceil(list.Padding.Y + list.Padding.W)
      local drop_above = desired > below and above > below
      local available = drop_above and above or below
      local transform = list.RectTransform
      transform.Anchor = drop_above and gui.Anchor.TopCenter or gui.Anchor.BottomCenter
      transform.Pivot = drop_above and gui.Pivot.BottomCenter or gui.Pivot.TopCenter
      transform.NonScaledSize = self.environment.point(rect.Width, math.max(1, math.min(desired, available)))
      return true
   end
end

---@param self medical_icons.ui.Window
---@param component any
---@param names string[]
---@param selected string?
---@param labels function?
local function fill_dropdown(self, component, names, selected, labels)
   local previous = self.dropdown_names[component]
   if not previous then
      configure_dropdown(self, component)
   end
   local changed = not previous or #previous ~= #names
   for index, name in ipairs(names) do
      changed = changed or previous[index] ~= name
   end
   if changed then
      component.ClearChildren()
      local copied = {}
      for index, name in ipairs(names) do
         copied[index] = name
         local item = component.AddItem(labels and labels(name) or name, name)
         -- Высота строки сохраняется при изменении высоты раскрытого списка.
         local transform = item.RectTransform
         transform.MinSize = self.environment.point(transform.MinSize.X, component.Rect.Height)
         transform.MaxSize = self.environment.point(transform.MaxSize.X, component.Rect.Height)
         fit_dropdown_text(item)
      end
      self.dropdown_names[component] = copied
   end
   component.Enabled = #names > 0
   if #names == 0 then
      component.Text = ""
   end
   if selected and component.SelectedData ~= selected then
      component.SelectItem(selected)
   end
end

---@param self medical_icons.ui.Window
---@param identifier string
---@return string
local function item_label(self, identifier)
   local prefab = self.environment.item_prefabs.GetItemPrefab(identifier)
   return prefab and prefab.Name.Value or identifier
end

---@param self medical_icons.ui.Window
---@param index integer
---@param manual boolean?
local function update_layer(self, index, manual)
   local row = self.rows[index]
   local setting = self.session:get_draft().overlaypacks[index]
   self.syncing = true
   for _, key in ipairs({ "scale", "x", "y" }) do
      if key ~= "scale" then
         row:get(key).Range = self.environment.vector(math.min(0, setting[key]), math.max(64, setting[key]))
      end
      row:get(key).BarScrollValue = setting[key]
      local value = key == "scale" and string.format("%.1f", setting[key]) or tostring(setting[key])
      row:get(key .. "_label").Text = self.text:get(key .. "_value", { value = value })
   end
   row:get("position").SelectItem(manual and "custom" or state.get_position(setting))
   self.syncing = false
end

---@param self medical_icons.ui.Window
---@param index integer
---@param key string
local function move_slider(self, index, key)
   if self.syncing then
      return true
   end
   local setting = self.session:get_draft().overlaypacks[index]
   local value = self.rows[index]:get(key).BarScrollValue
   setting[key] = key == "scale" and math.max(0, math.min(3, math.floor(value * 10 + 0.5) / 10))
      or math.floor(value + 0.5)
   self.session:set_transform(index, setting.scale, setting.x, setting.y)
   update_layer(self, index, key ~= "scale")
   self:refresh_draw_data()
   return true
end

---@param self medical_icons.ui.Window
---@param index integer
---@return string[]
local function available_overlays(self, index)
   local settings = self.session:get_draft()
   local setting = settings.overlaypacks[index]
   local available = { setting.name }
   for _, name in ipairs(self.registry.overlaypack_names) do
      local used = false
      for _, other in ipairs(settings.overlaypacks) do
         used = used or other.name == name
      end
      if not used then
         available[#available + 1] = name
      end
   end
   return available
end

---@param self medical_icons.ui.Window
---@param index integer
local function bind_layer(self, index)
   local row = self.rows[index]
   local setting = self.session:get_draft().overlaypacks[index]
   self.syncing = true
   fill_dropdown(self, row:get("overlay"), available_overlays(self, index), setting.name)
   fill_dropdown(self, row:get("position"), position_names, state.get_position(setting), function(name)
      return self.text:get("position_" .. name:gsub("-", "_"))
   end)
   self.syncing = false
   row:get("overlay").OnSelected = function(_, name)
      if not self.syncing and tostring(name) ~= self.session:get_draft().overlaypacks[index].name then
         local before = self.session:get_draft()
         local had_duplicate = false
         for other_index, layer in ipairs(before.overlaypacks) do
            if other_index ~= index then
               if layer.name == tostring(name) then
                  return false
               end
               had_duplicate = had_duplicate or layer.name == before.overlaypacks[index].name
            end
         end
         self.session:set_overlay(index, tostring(name))
         self.syncing = true
         for other_index, other_row in ipairs(self.rows) do
            if other_index ~= index then
               fill_dropdown(
                  self,
                  other_row:get("overlay"),
                  available_overlays(self, other_index),
                  self.session:get_draft().overlaypacks[other_index].name
               )
            end
         end
         self.syncing = false
         self:refresh_draw_data()
         if had_duplicate then
            local tree = self.tree
            self.environment.defer(function()
               if self.tree ~= tree or self.rows[index] ~= row then
                  return
               end
               self.syncing = true
               fill_dropdown(
                  self,
                  row:get("overlay"),
                  available_overlays(self, index),
                  self.session:get_draft().overlaypacks[index].name
               )
               self.syncing = false
            end)
         end
      end
      return true
   end
   row:get("position").OnSelected = function(_, name)
      if not self.syncing and tostring(name) ~= "custom" then
         self.session:set_position(index, tostring(name))
         update_layer(self, index)
         self:refresh_draw_data()
      end
      return true
   end
   row:get("remove").ToolTip = self.text:get("remove_hint")
   row:get("remove").OnClicked = function()
      self.session:remove_overlay(index)
      self:refresh()
      return true
   end
   for _, key in ipairs({ "scale", "x", "y" }) do
      local slider_key = key
      row:get(key).OnMoved = function()
         return move_slider(self, index, slider_key)
      end
   end
   update_layer(self, index)
end

function view.new(options)
   local builder = options.builder or ui_schema.new()
   local read_text = options.read_text or File.Read
   local document, err = builder:parse(read_text(options.mod_path .. "/Lua/limanchel/medical_icons/ui/view/main.json"))
   if not document then
      error(err:error(), 0)
   end
   return setmetatable({
      builder = builder,
      environment = options.environment or {
         gui = GUI,
         hud_scale = function()
            return GameSettings.CurrentConfig.Graphics.HUDScale
         end,
         item_prefabs = ItemPrefab,
         point = Point,
         vector = Vector2,
         defer = function(action)
            Timer.Wait(action, 1)
         end,
      },
      document = document,
      registry = options.registry,
      session = options.session,
      painter = options.painter,
      text = options.text,
      callbacks = options.callbacks,
      preview = options.preview,
      rows = {},
      tree = nil,
      syncing = false,
      draw_data = {},
      dropdown_names = {},
   }, Window_mt)
end

---@private
function Window:resources()
   local gui = self.environment.gui
   local scale = gui.Scale
   local hud_scale = self.environment.hud_scale()
   local resources = { empty = "", body_font = gui.Style.Font, heading_font = gui.Style.SubHeadingFont }
   -- На малых экранах оставляем место для чтения, на больших учитываем и разрешение.
   local window_scale = math.max(hud_scale, scale)
   local fraction = math.min(0.96, 0.9 * hud_scale)
   resources.window_size = self.environment.vector(fraction, fraction)
   resources.window_max = self.environment.point(math.floor(1240 * window_scale), math.floor(790 * window_scale))
   for _, key in ipairs(static_keys) do
      resources[key] = self.text:get(key)
   end
   resources.draw_large = function(batch, component)
      self.painter:draw(batch, component, self.draw_data.large, 3 * scale)
   end
   for index = 1, 5 do
      local slot = index
      resources["draw_sample_" .. index] = function(batch, component)
         self.painter:draw(batch, component, self.draw_data[slot], scale)
      end
   end
   -- Нижняя четверть карточки должна вмещать дорожку с высотой из активного стиля игры.
   local slider_style = gui.Style.GetComponentStyle("GUISlider")
   local slider_height = slider_style and slider_style.Height or 0
   local height = math.max(92, math.floor(112 * scale), 4 * slider_height)
   resources.row_min = self.environment.point(0, height)
   resources.row_max = self.environment.point(100000, height)
   resources.button_max = self.environment.point(100000, math.max(30, math.floor(38 * scale)))
   return resources
end

function Window:open(parent)
   self:close()
   self.tree = build(self, "menu", parent, self:resources())
   local tree = self.tree
   for _, action in ipairs({ "apply", "cancel", "reset", "workshop", "discussion" }) do
      local action_name = action
      local identifier = (action == "workshop" or action == "discussion") and action .. "_button" or action
      tree:get(identifier).OnClicked = function()
         self.callbacks[action_name]()
         return true
      end
   end
   tree:get("texturepack").OnSelected = function(_, name)
      if not self.syncing and tostring(name) ~= self.session:get_draft().texturepack then
         self.session:set_texturepack(tostring(name))
         self.callbacks.texturepack_changed()
         self:refresh()
      end
      return true
   end
   tree:get("preview_item").OnSelected = function(_, name)
      if not self.syncing then
         self.callbacks.select_item(tostring(name))
      end
      return true
   end
   tree:get("add_overlay").OnClicked = function()
      if self.session:add_overlay() then
         self:refresh()
      end
      return true
   end
   for index = 1, 5 do
      local slot = index
      tree:get("sample_" .. index).OnClicked = function()
         local item = self.preview.samples[slot]
         if item then
            self.callbacks.select_item(item)
         end
         return true
      end
   end
   self:refresh()
end

function Window:refresh()
   if not self.tree then
      return
   end
   local settings = self.session:get_draft()
   self.syncing = true
   fill_dropdown(self, self.tree:get("texturepack"), self.registry.texturepack_names, settings.texturepack)
   self.syncing = false
   local pack = self.registry.texturepacks[settings.texturepack]
   self.tree:get("item_count").Text = self.text:get("item_count", { count = #pack.item_atlas })
   self.tree:get("overlay_count").Text = self.text:get("overlay_count", { count = #settings.overlaypacks })
   local used = {}
   for _, layer in ipairs(settings.overlaypacks) do
      used[layer.name] = true
   end
   local available = false
   for _, name in ipairs(self.registry.overlaypack_names) do
      available = available or not used[name]
   end
   self.tree:get("add_overlay").Enabled = available
   local list = self.tree:get("overlay_list")
   local scroll = list.BarScroll
   for _, row in ipairs(self.rows) do
      self.dropdown_names[row:get("overlay")] = nil
      self.dropdown_names[row:get("position")] = nil
      dispose(row)
   end
   self.rows = {}
   for index in ipairs(settings.overlaypacks) do
      self.rows[index] = build(self, "overlay_row", list.Content.RectTransform, self:resources())
      bind_layer(self, index)
   end
   list.BarScroll = scroll
   self:refresh_preview()
end

function Window:refresh_preview()
   if not self.tree then
      return
   end
   local settings = self.session:get_draft()
   local names = {}
   for _, item in ipairs(self.registry.texturepacks[settings.texturepack].item_atlas) do
      names[#names + 1] = item.item
   end
   self.syncing = true
   fill_dropdown(self, self.tree:get("preview_item"), names, self.preview.item, function(name)
      return item_label(self, name)
   end)
   self.syncing = false
   for index = 1, 5 do
      local button = self.tree:get("sample_" .. index)
      button.Enabled = self.preview.samples[index] ~= nil
      button.Selected = self.preview.samples[index] ~= nil and self.preview.samples[index] == self.preview.item
      local item = self.preview.samples[index]
      button.ToolTip = item and item_label(self, item) or ""
   end
   self:refresh_draw_data()
end

function Window:refresh_draw_data()
   local settings = self.session:get_draft()
   self.draw_data = { large = item_plan.build(self.registry, settings, self.preview.item) }
   for index, item in ipairs(self.preview.samples) do
      self.draw_data[index] = item_plan.build(self.registry, settings, item)
   end
end

function Window:set_message(key, values)
   if self.tree then
      self.tree:get("feedback").Text = self.text:get(key)
      self.tree:get("feedback").ToolTip = values and values.error or ""
   end
end

function Window:close()
   for _, row in ipairs(self.rows) do
      dispose(row)
   end
   self.rows = {}
   if self.tree then
      dispose(self.tree)
      self.tree = nil
      self.painter:clear_cache()
   end
   self.draw_data = {}
   self.dropdown_names = {}
end

return view
