-- Геометрия после Draw и явная visual-фикстура hover без ввода ОС.
local app = assert(MEDICAL_ICONS_DEV_APP, "Нужен --capture-app")
assert(app.ready and app.is_open, "Сначала откройте настоящее окно кнопкой Esc")
local window = app.window
local row = assert(window.rows[1], "Нужен хотя бы один слой"):get("layer")
local list = window.tree:get("overlay_list")
local patch_id = "medical-icons.dev.polish.row"
local arguments = { "Microsoft.Xna.Framework.Graphics.SpriteBatch" }
local fixture = { draw_calls = 0, patched = false }
local function rect(component)
   local value = component.Rect
   return { x = value.X, y = value.Y, width = value.Width, height = value.Height, bottom = value.Bottom }
end
local function point(value)
   return { x = value.X, y = value.Y }
end
local function color(value)
   return { value.R, value.G, value.B, value.A }
end
local function record(label)
   assert(app.is_open, "Для кадра нужно открытое окно Medical Icons")
   local hint = window.tree:get("sample_hint")
   local bottom = -math.huge
   local samples = {}
   for index = 1, 5 do
      samples[index] = rect(window.tree:get("sample_" .. index))
      bottom = math.max(bottom, samples[index].bottom)
   end
   local text_top = hint.Rect.Y + hint.TextPos.Y + hint.TextOffset.Y - hint.Origin.Y * hint.TextScale
   local button
   for child in GUI.PauseMenu.GetAllChildren() do
      if tostring(child.UserData) == "MedicalIconsMenuButton" then
         button = child
      end
   end
   assert(button, "Потеряна кнопка Esc")
   local sibling
   for child in button.RectTransform.Parent.GUIComponent.Children do
      if child ~= button and LuaUserData.IsTargetType(child, "Barotrauma.GUIButton") then
         sibling = child
         break
      end
   end
   assert(sibling, "В группе кнопки Esc нет штатной кнопки")
   local result = {
      samples = samples,
      strip = rect(window.tree:get("sample_strip")),
      hint = rect(hint),
      text = tostring(hint.Text),
      text_position = point(hint.TextPos),
      text_offset = point(hint.TextOffset),
      text_origin = point(hint.Origin),
      text_size = point(hint.TextSize),
      text_scale = hint.TextScale,
      text_top = text_top,
      rect_gap = hint.Rect.Y - bottom,
      text_gap = text_top - bottom,
      row = {
         rect = rect(row),
         state = tostring(row.State),
         color = color(row.Color),
         hover = color(row.HoverColor),
         selected = color(row.SelectedColor),
      },
      selected_matches = list.SelectedComponent == row,
      draw_prefix_calls = fixture.draw_calls,
      draw_state = fixture.draw_state,
      esc_color = color(button.Color),
      esc_rect = rect(button),
      esc_sibling_rect = rect(sibling),
      esc_text_color = color(button.TextColor),
      app_is_open = app.is_open,
      gui_scale = GUI.Scale,
   }
   assert(result.rect_gap > 0 and result.text_gap > 0, "Подсказка налезает на образцы")
   assert(
      result.esc_rect.height == result.esc_sibling_rect.height,
      "Высота кнопки Esc отличается от штатной"
   )
   assert(
      result.esc_color[1] == 113 and result.esc_color[2] == 145 and result.esc_color[3] == 65,
      "Кнопка Esc потеряла модовый цвет"
   )
   assert(
      result.row.hover[1] == 67 and result.row.hover[2] == 92 and result.row.hover[3] == 43,
      "Неверный native hover"
   )
   assert(
      result.row.selected[1] == 81 and result.row.selected[2] == 106 and result.row.selected[3] == 50,
      "Неверный native selected"
   )
   if label == "hover" then
      assert(
         fixture.draw_calls > 0 and fixture.draw_state == "Hover",
         "Не подтверждён hover внутри Draw"
      )
   elseif label == "selected" then
      assert(
         result.selected_matches and result.row.state == "Selected",
         "Не подтверждён штатный selected"
      )
   end
   File.Write("LocalMods/medical-icons/dev-ui-polish-" .. label .. ".json", json.serialize(result))
   print("MEDICAL_ICONS_DEV_UI_POLISH " .. label .. " " .. json.serialize(result))
end
function fixture.clear()
   if fixture.patched then
      Hook.RemovePatch(patch_id, "Barotrauma.GUIFrame", "Draw", arguments, Hook.HookMethodType.Before)
      assert(fixture.draw_calls > 0, "Draw-фикстура hover не исполнялась")
      fixture.patched = false
   end
   list.Deselect()
end
function fixture.selected()
   fixture.clear()
   list.Select(0)
   assert(list.SelectedComponent == row, "Штатный Select не выбрал строку")
end
function fixture.hover()
   assert(app.is_open, "Для hover нужно открытое окно Medical Icons")
   fixture.clear()
   LuaUserData.RegisterType("Barotrauma.GUIComponent+ComponentState")
   local states = LuaUserData.CreateStatic("Barotrauma.GUIComponent+ComponentState")
   fixture.draw_calls = 0
   Hook.Patch(patch_id, "Barotrauma.GUIFrame", "Draw", arguments, function(instance)
      if instance == row then
         row.State = states.Hover
         fixture.draw_state = tostring(row.State)
         fixture.draw_calls = fixture.draw_calls + 1
      end
   end, Hook.HookMethodType.Before)
   fixture.patched = true
end
fixture.record = record
MEDICAL_ICONS_DEV_POLISH = fixture
record("default")
