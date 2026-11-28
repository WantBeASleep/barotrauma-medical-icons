local pause_entry = {}
local Entry = {}
local Entry_mt = { __index = Entry }
local button_tag = "MedicalIconsMenuButton"

---@param self medical_icons.ui.PauseEntry
---@return any
local function find_list(self)
   local menu = self.api.gui.PauseMenu
   if not menu then
      return
   end
   local named = menu.FindChild("PauseMenuList", true)
   if named then
      return named
   end
   local resume = self.api.resume_text()
   for child in menu.GetAllChildren() do
      if self.api.is_type(child, "Barotrauma.GUILayoutGroup") then
         for button in child.Children do
            if
               self.api.is_type(button, "Barotrauma.GUIButton")
               and self.api.text_equals(tostring(button.Text.Value), resume)
            then
               return child
            end
         end
      end
   end
end

function pause_entry.new(api)
   return setmetatable({ api = api }, Entry_mt)
end

function Entry:sync(callback)
   local list = find_list(self)
   if not list then
      return
   end
   local gui = self.api.gui
   self.button = list.FindChild(button_tag)
   if not self.button then
      self.button = gui.Button(
         gui.RectTransform(self.api.vector(1, 0.1), list.RectTransform),
         "Medical Icons",
         gui.Alignment.Center,
         "GUIButtonSmallFreeScale"
      )
      self.button.UserData = button_tag
      self.button.RectTransform.MinSize = self.api.point(0, math.max(34, math.floor(44 * gui.Scale)))
      self.button.TextBlock.Font = gui.Style.SubHeadingFont
      self.button.TextBlock.AutoScaleHorizontal = true
      self.button.TextBlock.AutoScaleVertical = true
      self.button.Color = self.api.color(113, 145, 65)
      self.button.HoverColor = self.api.color(157, 185, 92)
      self.button.PressedColor = self.api.color(87, 118, 51)
      self.button.SelectedColor = self.api.color(136, 165, 78)
      self.button.TextColor = self.api.color(235, 234, 189)
   end
   self.button.OnClicked = function()
      callback()
      return true
   end
end

function Entry:remove()
   if self.button then
      self.button.RemoveFromGUIUpdateList(true)
      self.button.Visible = false
      self.button.RectTransform.Parent = nil
      self.button = nil
   end
end

return pause_entry
