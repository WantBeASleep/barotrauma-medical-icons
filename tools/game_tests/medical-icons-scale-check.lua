local gui = LuaUserData.CreateStatic("Barotrauma.GUI")
local text_manager = LuaUserData.CreateStatic("Barotrauma.TextManager")
local graphics = LuaUserData.CreateStatic("Barotrauma.GameSettings").CurrentConfig.Graphics

---@param component any
---@return table
local function rect(component)
   local r = component.Rect
   return { x = r.X, y = r.Y, width = r.Width, height = r.Height, right = r.Right, bottom = r.Bottom }
end

---@param left table
---@param right table
---@return boolean
local function same_rect(left, right)
   return left.x == right.x and left.y == right.y and left.width == right.width and left.height == right.height
end

---@param bounds table
---@param component any
---@param description string
---@return table
local function assert_inside_card(bounds, component, description)
   local actual = rect(component)
   assert(
      actual.width > 0
         and actual.height > 0
         and actual.x >= bounds.x
         and actual.y >= bounds.y
         and actual.right <= bounds.right
         and actual.bottom <= bounds.bottom,
      string.format(
         "%s выходит за карточку слоя: [%d,%d..%d,%d] вне [%d,%d..%d,%d]",
         description,
         actual.x,
         actual.y,
         actual.right,
         actual.bottom,
         bounds.x,
         bounds.y,
         bounds.right,
         bounds.bottom
      )
   )
   return actual
end

---@param window any
---@return table
local function check_layer_sliders(window)
   local layer_list_content
   for child in window.GetAllChildren() do
      if LuaUserData.IsTargetType(child, "Barotrauma.GUIDropDown") and child.ListBox.Content.CountChildren == 5 then
         for option in child.ListBox.Content.Children do
            if tostring(option.UserData) == "bottom-right" then
               local layer_content = child.Parent
               local layer_card = layer_content.Parent
               layer_list_content = layer_card.Parent
               break
            end
         end
         if layer_list_content then
            break
         end
      end
   end
   assert(layer_list_content, "Нет ни одной карточки слоя")

   local layers = {}
   for card in layer_list_content.Children do
      local bounds = rect(card)
      local sliders = {}
      layers[#layers + 1] = { card = bounds, sliders = sliders }
      for inset in card.Children do
         for child in inset.Children do
            if LuaUserData.IsTargetType(child, "Barotrauma.GUIScrollBar") then
               assert(child.IsHorizontal, "Ожидался горизонтальный ползунок")
               local label = string.format("слой %d, ползунок %d", #layers, #sliders + 1)
               local track = assert_inside_card(bounds, child.Frame, "Дорожка, " .. label)
               local handle = assert_inside_card(bounds, child.Bar, "Ручка, " .. label)
               assert_inside_card(bounds, child.Bar.Frame, "Рамка ручки, " .. label)
               sliders[#sliders + 1] = { track = track, handle = handle }
            end
         end
      end
      assert(#sliders == 3, "В карточке слоя должно быть три ползунка")
   end
   assert(#layers > 0, "Список слоёв пуст")
   return layers
end

local pause_menu = assert(gui.PauseMenu, "Меню паузы закрыто")
local subtitle = tostring(text_manager.Get("medicalicons.ui.subtitle").Value)
local window
for child in pause_menu.GetAllChildren() do
   if LuaUserData.IsTargetType(child, "Barotrauma.GUITextBlock") and tostring(child.Text) == subtitle then
      window = child.Parent.Parent.Parent
      break
   end
end
assert(window, "Окно Medical Icons не открылось")
local viewport = rect(gui.Canvas.Instance)
local profile = json.parse(File.Read("instance.json")).profile
assert(
   viewport.width == profile.width and viewport.height == profile.height,
   string.format(
      "Фактическое разрешение %d×%d отличается от заданного %d×%d",
      viewport.width,
      viewport.height,
      profile.width,
      profile.height
   )
)
local window_rect = rect(window)
assert(window_rect.width > 0 and window_rect.height > 0, "Окно имеет пустые границы")
assert(
   window_rect.x >= viewport.x and window_rect.right <= viewport.right,
   "Окно выходит за экран по горизонтали"
)
assert(
   window_rect.y >= viewport.y and window_rect.bottom <= viewport.bottom,
   "Окно выходит за экран по вертикали"
)
if viewport.height >= 1080 and viewport.width * 9 == viewport.height * 16 then
   local scale = gui.Scale
   assert(
      math.abs(window_rect.width - 1240 * scale) <= 1 and math.abs(window_rect.height - 790 * scale) <= 1,
      "Размер окна не соответствует масштабу интерфейса"
   )
end

local layers = check_layer_sliders(window)
local preview
local max_count = 0
for child in window.GetAllChildren() do
   if LuaUserData.IsTargetType(child, "Barotrauma.GUIDropDown") then
      local count = child.ListBox.Content.CountChildren
      if count > max_count then
         max_count = count
         preview = child
      end
   end
end
assert(preview and max_count > 8, "Список предпросмотра не найден")
assert(not preview.Dropped, "Список уже раскрыт")
local dropdown = rect(preview)
local button = rect(preview.Button)
local frame = rect(preview.Button.Frame)
local selected = preview.Button.TextBlock
assert(
   same_rect(dropdown, button) and same_rect(button, frame),
   "Границы списка, его кнопки и фона различаются"
)
assert(
   selected.AutoScaleHorizontal and selected.AutoScaleVertical,
   "Не включена подгонка выбранной подписи"
)
preview.Button.OnClicked.Invoke(preview.Button, preview.Button.UserData)
assert(preview.Dropped, "Штатный обработчик не раскрыл список")
local list = rect(preview.ListBox)
assert(
   list.y >= viewport.y and list.bottom <= viewport.bottom,
   "Раскрытый список выходит за экран по вертикали"
)
assert(
   list.x == dropdown.x and list.width == dropdown.width,
   "Раскрытый список не выровнен по кнопке"
)
assert(
   list.y == dropdown.bottom or list.bottom == dropdown.y,
   "Раскрытый список не примыкает к кнопке"
)
assert(preview.ListBox.ScrollBarVisible, "У длинного списка не видна прокрутка")
local last_row
for row in preview.ListBox.Content.Children do
   last_row = row
   assert(
      row.Rect.Height == dropdown.height,
      "Высота строки меняется при раскрытии списка"
   )
   assert(
      row.AutoScaleHorizontal and row.AutoScaleVertical,
      "Не включена подгонка подписи строки"
   )
end
preview.ListBox.BarScroll = 1
preview.ListBox.RecalculateChildren()
local content = rect(preview.ListBox.Content)
local last = rect(last_row)
assert(
   last.y >= content.y and last.bottom <= content.bottom + 1,
   "Прокрутка не показала последнюю строку"
)
return {
   hud_scale = graphics.HUDScale,
   text_scale = graphics.TextScale,
   gui_scale = gui.Scale,
   ui_width = gui.UIWidth,
   window = window_rect,
   dropdown = dropdown,
   button = button,
   frame = frame,
   list = list,
   count = max_count,
   layers = layers,
   slider_style_height = GUI.Style.GetComponentStyle("GUISlider").Height,
   viewport = viewport,
   scroll = preview.ListBox.ScrollBarVisible,
}
