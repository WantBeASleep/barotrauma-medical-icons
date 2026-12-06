local pause_entry = {}
local Entry = {}
local Entry_mt = { __index = Entry }
local button_tag = "MedicalIconsMenuButton"

---@param self medical_icons.ui.PauseEntry
---@param list any
---@param resume string
---@return any
local function find_resume(self, list, resume)
   for button in list.Children do
      if
         self.api.is_type(button, "Barotrauma.GUIButton")
         and self.api.text_equals(tostring(button.Text.Value), resume)
      then
         return button
      end
   end
end

---@param self medical_icons.ui.PauseEntry
---@return any, any
local function find_list(self)
   local menu = self.api.gui.PauseMenu
   if not menu then
      return
   end
   local named = menu.FindChild("PauseMenuList", true)
   local resume = self.api.resume_text()
   if named then
      return named, find_resume(self, named, resume)
   end
   for child in menu.GetAllChildren() do
      if self.api.is_type(child, "Barotrauma.GUILayoutGroup") then
         local button = find_resume(self, child, resume)
         if button then
            return child, button
         end
      end
   end
end

---@param self medical_icons.ui.PauseEntry
---@param list any
local function fit_panel(self, list)
   local list_rect = list.RectTransform
   local panel = list_rect.Parent
   local list_fraction = list_rect.RelativeSize.Y
   if not panel or not panel.Parent or list_fraction <= 0 then
      return
   end
   local occupied, count = 0, 0
   for button in list.Children do
      if button.Visible and not button.IgnoreLayoutGroups then
         occupied = occupied + button.Rect.Height
         count = count + 1
      end
   end
   local gaps = math.max(0, count - 1)
   occupied = occupied + gaps * list.AbsoluteSpacing
   local needed = math.ceil(occupied / list_fraction)
   local fitted_height = math.min(needed, panel.MaxSize.Y, panel.Parent.Rect.Height)
   if fitted_height <= panel.Rect.Height then
      return
   end

   local original = panel.MinSize
   local fitted = self.api.point(original.X, fitted_height)
   panel.MinSize = fitted
   self.panel_fit = { panel = panel, original = original, fitted = fitted }
end

function pause_entry.new(api)
   return setmetatable({ api = api }, Entry_mt)
end

function Entry:sync(callback)
   local list, resume = find_list(self)
   if not list then
      return
   end
   if self.button and self.button.RectTransform.Parent ~= list.RectTransform then
      self:remove()
   end
   local gui = self.api.gui
   self.button = list.FindChild(button_tag)
   if not self.button then
      local sibling = resume and resume.RectTransform
      self.button = gui.Button(
         gui.RectTransform(sibling and sibling.RelativeSize or self.api.vector(1, 0.1), list.RectTransform),
         "Medical Icons",
         gui.Alignment.Center,
         "GUIButtonSmallFreeScale"
      )
      self.button.UserData = button_tag
      if sibling then
         self.button.RectTransform.MinSize = sibling.MinSize
         self.button.RectTransform.MaxSize = sibling.MaxSize
         self.button.TextBlock.Font = resume.TextBlock.Font
      end
      self.button.TextBlock.AutoScaleHorizontal = true
      self.button.TextBlock.AutoScaleVertical = true
      self.button.Color = self.api.color(113, 145, 65)
      self.button.HoverColor = self.api.color(157, 185, 92)
      self.button.PressedColor = self.api.color(87, 118, 51)
      self.button.SelectedColor = self.api.color(136, 165, 78)
      self.button.TextColor = self.api.color(235, 234, 189)
      fit_panel(self, list)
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
   if self.panel_fit then
      local fit = self.panel_fit
      local minimum = fit.panel.MinSize
      if minimum.X == fit.fitted.X and minimum.Y == fit.fitted.Y then
         fit.panel.MinSize = fit.original
      end
      self.panel_fit = nil
   end
end

return pause_entry
