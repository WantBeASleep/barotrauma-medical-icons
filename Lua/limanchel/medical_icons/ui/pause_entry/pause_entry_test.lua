local busted = require("busted")
local assert = require("luassert")

local function component(kind, children, tag, text)
   local item = { kind = kind, children = children or {}, UserData = tag, Text = { Value = text } }
   item.RectTransform = { owner = item }
   -- C# IEnumerable в LuaCs возвращает сам элемент, а не пару ipairs.
   local function iterator(values)
      local index = 0
      return function()
         index = index + 1
         return values[index]
      end
   end
   setmetatable(item, {
      __index = function(_, key)
         if key == "Children" then
            return iterator(item.children)
         end
      end,
   })
   function item.GetAllChildren()
      local all = {}
      local function visit(parent)
         for _, child in ipairs(parent.children) do
            all[#all + 1] = child
            visit(child)
         end
      end
      visit(item)
      return iterator(all)
   end
   function item.FindChild(value, recursive)
      for _, child in ipairs(item.children) do
         if child.UserData == value then
            return child
         end
         if recursive then
            local found = child.FindChild(value, true)
            if found then
               return found
            end
         end
      end
   end
   return item
end

local function fixture(named, uppercase)
   local module_ok, module = pcall(require, "limanchel.medical_icons.ui.pause_entry.pause_entry")
   assert.is_true(module_ok, tostring(module))
   local list = component(
      "GUILayoutGroup",
      { component("GUIButton", {}, nil, uppercase and "ПРОДОЛЖИТЬ" or "Продолжить") },
      named and "PauseMenuList"
   )
   local foreign = component("GUILayoutGroup", { component("GUIButton", {}, nil, "Чужая кнопка") })
   local panel = component("GUIFrame", { list })
   panel.Rect = { Height = 300 }
   panel.RectTransform.Rect = panel.Rect
   panel.RectTransform.MinSize = { X = 250, Y = 300 }
   panel.RectTransform.MaxSize = { X = 10000, Y = 10000 }
   panel.RectTransform.Parent = { Rect = { Height = 400 } }
   list.Rect = { Height = 240 }
   list.RectTransform.Parent = panel.RectTransform
   list.RectTransform.RelativeSize = { X = 0.7, Y = 0.8 }
   list.AbsoluteSpacing = 22
   list.RelativeSpacing = 0
   local resume = list.children[1]
   resume.Rect = { Height = 24 }
   resume.TextBlock = { Font = "vanilla" }
   resume.RectTransform.RelativeSize = { X = 0.95, Y = 0.1 }
   resume.RectTransform.MinSize = { X = 0, Y = 24 }
   resume.RectTransform.MaxSize = { X = 10000, Y = 24 }
   resume.Visible = true
   local gui = {
      Scale = 1.5,
      Style = { SubHeadingFont = "heading" },
      PauseMenu = component("GUIFrame", { foreign, panel }),
      Alignment = { Center = 0 },
   }
   local created = 0
   function gui.RectTransform(size, parent)
      return { Parent = parent, RelativeSize = size, MinSize = { X = 0, Y = 0 } }
   end
   function gui.Button(rect)
      created = created + 1
      local button = component("GUIButton")
      button.TextBlock = {}
      button.RectTransform = rect
      button.Rect = { Height = math.floor(rect.Parent.owner.Rect.Height * rect.RelativeSize.Y) }
      button.Visible = true
      function button.RemoveFromGUIUpdateList() end
      table.insert(rect.Parent.owner.children, button)
      return button
   end
   local entry = module.new({
      gui = gui,
      vector = function(x, y)
         return { X = x, Y = y }
      end,
      point = function(x, y)
         return { X = x, Y = y }
      end,
      color = function(r, g, b)
         return { r, g, b }
      end,
      is_type = function(item, name)
         return name == "Barotrauma." .. item.kind
      end,
      text_equals = function(left, right)
         return left == right or (left == "ПРОДОЛЖИТЬ" and right == "Продолжить")
      end,
      resume_text = function()
         return "Продолжить"
      end,
   })
   return entry, list, foreign, function()
      return created
   end
end

busted.describe("Кнопка штатного меню паузы", function()
   busted.it(
      "использует размеры штатной кнопки и освобождает место в переполненной панели",
      function()
         local entry, list = fixture(true)
         local resume = list.children[1]
         for _ = 2, 6 do
            table.insert(list.children, resume)
         end
         local panel = list.RectTransform.Parent
         entry:sync(function() end)
         local button = list.children[7]
         assert.are.same(resume.RectTransform.RelativeSize, button.RectTransform.RelativeSize)
         assert.are.same(resume.RectTransform.MinSize, button.RectTransform.MinSize)
         assert.are.same(resume.RectTransform.MaxSize, button.RectTransform.MaxSize)
         assert.are.equal(375, panel.MinSize.Y)
         entry:remove()
         assert.are.same({ X = 250, Y = 300 }, panel.MinSize)
      end
   )

   busted.it(
      "ограничивает расширение панели высотой области паузы",
      function()
         local entry, list = fixture(true)
         local resume = list.children[1]
         for _ = 2, 6 do
            table.insert(list.children, resume)
         end
         local panel = list.RectTransform.Parent
         panel.Parent.Rect.Height = 350
         entry:sync(function() end)
         assert.are.equal(350, panel.MinSize.Y)
      end
   )

   busted.it(
      "находит Resume после изменения регистра игровым стилем",
      function()
         local entry, list, _, count = fixture(false, true)
         entry:sync(function() end)
         assert.are.equal(1, count())
         assert.are.equal("MedicalIconsMenuButton", list.children[2].UserData)
      end
   )

   for _, named in ipairs({ false, true }) do
      busted.it(
         "находит вложенную группу " .. (named and "с тегом" or "без тега"),
         function()
            local entry, list, foreign, count = fixture(named)
            local clicked = 0
            entry:sync(function()
               clicked = clicked + 1
            end)
            entry:sync(function()
               clicked = clicked + 2
            end)
            assert.are.equal(1, count())
            assert.are.equal(1, #foreign.children)
            local button = list.children[2]
            assert.are.equal("MedicalIconsMenuButton", button.UserData)
            button.OnClicked()
            assert.are.equal(2, clicked)
            entry:remove()
            entry:remove()
            assert.is_nil(button.RectTransform.Parent)
            assert.is_false(button.Visible)
            assert.are.equal("Продолжить", list.children[1].Text.Value)
         end
      )
   end
end)
