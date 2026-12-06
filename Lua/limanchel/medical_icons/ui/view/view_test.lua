local busted = require("busted")
local assert = require("luassert")
local state = require("limanchel.medical_icons.ui.state.state")
local view = require("limanchel.medical_icons.ui.view.view")

local function fixture(duplicates, item_entries, prefabs)
   local registry = {
      texturepack_names = { "default", "other" },
      overlaypack_names = { "a", "b", "c" },
      texturepacks = { default = { item_atlas = item_entries or {} }, other = { item_atlas = {} } },
      overlaypacks = { a = { item_overlays = {} }, b = { item_overlays = {} }, c = { item_overlays = {} } },
   }
   local session = state.new(registry, {
      version = 3,
      texturepack = "default",
      overlaypacks = {
         { name = "a", scale = 1, x = 0, y = 0 },
         { name = duplicates and "a" or "b", scale = 1, x = 0, y = 0 },
      },
   })
   local trees, active, deferred = {}, nil, {}
   local function control()
      local object = {
         Content = { RectTransform = {} },
         RectTransform = {},
         Rect = { Y = 0, Height = 30 },
         BarScroll = 0.7,
         clears = 0,
         names = {},
         labels = {},
         items = {},
         Button = { TextBlock = {}, RectTransform = {}, Frame = { RectTransform = {} } },
         ListBox = { RectTransform = {}, Spacing = 0, Padding = { Y = 0, W = 0 } },
      }
      function object.ClearChildren()
         assert.is_not.equal(active, object, "очистка dropdown внутри его OnSelected")
         object.clears = object.clears + 1
         object.names = {}
         object.labels = {}
         object.items = {}
      end
      function object.AddItem(label, name)
         object.names[#object.names + 1] = name
         object.labels[name] = label
         local item = { RectTransform = { MinSize = { X = 0 }, MaxSize = { X = 100000 } } }
         object.items[name] = item
         return item
      end
      function object.SelectItem(name)
         object.SelectedData = name
      end
      function object.choose(name)
         active = object
         local ok, result = pcall(object.OnSelected, nil, name)
         active = nil
         assert.is_true(ok, tostring(result))
         if result ~= false then
            object.SelectedData = name
         end
      end
      return object
   end
   local builder = {}
   function builder:parse()
      return {}
   end
   function builder.build(_builder, _document, name)
      local controls = setmetatable({}, {
         __index = function(items, key)
            local object = control()
            rawset(items, key, object)
            return object
         end,
      })
      local tree = { name = name, controls = controls }
      function tree:get(id)
         return controls[id]
      end
      function tree:dispose()
         for _, object in pairs(controls) do
            assert.is_not.equal(active, object, "удаление dropdown внутри его OnSelected")
         end
         return true
      end
      trees[#trees + 1] = tree
      return tree
   end
   local window
   window = view.new({
      mod_path = "/test",
      builder = builder,
      read_text = function()
         return "{}"
      end,
      environment = {
         hud_scale = function()
            return 1
         end,
         gui = {
            Style = {
               GetComponentStyle = function()
                  return {}
               end,
            },
            Scale = 1,
            Anchor = { TopCenter = "top", BottomCenter = "bottom" },
            Pivot = { TopCenter = "top", BottomCenter = "bottom" },
            Canvas = { Instance = { Rect = { Y = 0, Height = 720 } } },
         },
         item_prefabs = {
            GetItemPrefab = function(name)
               return (prefabs or {})[name]
            end,
         },
         defer = function(action)
            deferred[#deferred + 1] = action
         end,
         vector = function(x, y)
            return { X = x, Y = y }
         end,
         point = function(x, y)
            return { x, y }
         end,
      },
      registry = registry,
      session = session,
      painter = { clear_cache = function() end },
      preview = {
         item = item_entries and item_entries[1].item,
         samples = item_entries and { item_entries[1].item } or {},
      },
      text = {
         get = function(_, key)
            return key
         end,
      },
      callbacks = {
         select_item = function(name)
            window.preview.item = name
            window:refresh_preview()
         end,
         texturepack_changed = function() end,
      },
   })
   window:open({})
   return window,
      trees,
      session,
      function()
         for _, action in ipairs(deferred) do
            action()
         end
         deferred = {}
      end
end

busted.describe("Масштаб окна", function()
   busted.it(
      "оставляет место для штатного ползунка высотой 45 пикселей на 2560×1080",
      function()
         local window = fixture()
         window.environment.gui.Style.GetComponentStyle = function(name)
            assert.are.equal("GUISlider", name)
            return { Height = 45 }
         end
         window.environment.gui.Scale = 1.1
         local resources = window:resources()
         local height = resources.row_min[2]
         -- Внешний отступ карточки 8%, начало дорожки — 73% её внутренней высоты.
         local track_bottom = math.floor(height * 0.08) + math.floor(height * 0.84 * 0.73) + 45
         assert.is_true(track_bottom < height)
         assert.are.equal(height, resources.row_max[2])
         window:close()
      end
   )
   busted.it(
      "учитывает HUD, разрешение и оставляет место у краёв экрана",
      function()
         local window = fixture()
         for _, sample in ipairs({
            { hud = 1, gui = 1, width = 1240, height = 790, fraction = 0.9 },
            { hud = 1.25, gui = 2.5, width = 3100, height = 1975, fraction = 0.96 },
            { hud = 0.75, gui = 0.5, width = 930, height = 592, fraction = 0.675 },
         }) do
            window.environment.hud_scale = function()
               return sample.hud
            end
            window.environment.gui.Scale = sample.gui
            local resources = window:resources()
            assert.are.same({ sample.width, sample.height }, resources.window_max)
            assert.are.equal(sample.fraction, resources.window_size.Y)
         end
         window:close()
      end
   )
end)

busted.describe("Выбор в нативных dropdown", function()
   busted.it(
      "подгоняет подписи и выравнивает кнопку с фоном по границам dropdown",
      function()
         local window, trees = fixture(false, { { item = "long_item_name" } })
         local dropdown = trees[1]:get("preview_item")
         local label = dropdown.Button.TextBlock
         assert.is_true(label.AutoScaleHorizontal)
         assert.is_true(label.AutoScaleVertical)
         assert.is_true(dropdown.items.long_item_name.AutoScaleHorizontal)
         assert.is_true(dropdown.items.long_item_name.AutoScaleVertical)
         assert.are.same({ 0, 30 }, dropdown.items.long_item_name.RectTransform.MinSize)
         assert.are.same({ 100000, 30 }, dropdown.items.long_item_name.RectTransform.MaxSize)
         for _, component in ipairs({ dropdown, dropdown.Button, dropdown.Button.Frame }) do
            assert.are.same({ 0, 0 }, component.RectTransform.MinSize)
            assert.are.same({ 100000, 32 }, component.RectTransform.MaxSize)
         end
         window:close()
      end
   )
   busted.it(
      "ограничивает раскрытый список доступной областью холста",
      function()
         local window, trees = fixture()
         local dropdown = trees[1]:get("texturepack")
         dropdown.Rect = { Y = 680, Width = 180, Height = 30 }
         dropdown.OnDropped()
         local transform = dropdown.ListBox.RectTransform
         assert.are.equal("top", transform.Anchor)
         assert.are.equal("bottom", transform.Pivot)
         assert.are.same({ 180, 60 }, transform.NonScaledSize)
         dropdown.Rect.Y = 10
         dropdown.OnDropped()
         assert.are.equal("bottom", transform.Anchor)
         assert.are.equal("top", transform.Pivot)
         assert.are.same({ 180, 60 }, transform.NonScaledSize)
         window:close()
      end
   )
   for _, names in ipairs({ { "Морфин", "Фентанил" }, { "Morphine", "Fentanyl" } }) do
      busted.it("показывает игровые названия: " .. names[1], function()
         local window, trees = fixture(false, { { item = "antidama1" }, { item = "antidama2" } }, {
            antidama1 = { Name = { Value = names[1] } },
            antidama2 = { Name = { Value = names[2] } },
         })
         local dropdown = trees[1]:get("preview_item")
         assert.are.equal(names[1], dropdown.labels.antidama1)
         assert.are.equal(names[2], dropdown.labels.antidama2)
         assert.are.equal(names[1], trees[1]:get("sample_1").ToolTip)
         dropdown.choose("antidama2")
         assert.are.equal("antidama2", window.preview.item)
         assert.are.equal("antidama2", dropdown.SelectedData)
         window:close()
      end)
   end
   busted.it("оставляет ID для предмета без загруженного prefab", function()
      local window, trees = fixture(false, { { item = "missing_item" } })
      assert.are.equal("missing_item", trees[1]:get("preview_item").labels.missing_item)
      assert.are.equal("missing_item", trees[1]:get("sample_1").ToolTip)
      window:close()
   end)
   busted.it("legacy duplicate→free не оставляет доступным занятый набор", function()
      local window, trees, session, flush = fixture(true)
      local dropdown = trees[2]:get("overlay")
      dropdown.choose("c")
      dropdown.choose("a")
      assert.are.equal("c", session:get_draft().overlaypacks[1].name)
      flush()
      assert.are.same({ "c", "b" }, dropdown.names)
      window:close()
   end)
   busted.it("отложенное обновление не обращается к закрытому GUI", function()
      local window, trees, _, flush = fixture(true)
      trees[2]:get("overlay").choose("c")
      window:close()
      assert.has_no.errors(flush)
   end)
   busted.it(
      "пустой каталог очищает старую подпись и не выделяет отключённые образцы",
      function()
         local window, trees = fixture()
         trees[1]:get("preview_item").Text = "старый предмет"
         window:refresh_preview()
         assert.are.equal("", trees[1]:get("preview_item").Text)
         for index = 1, 5 do
            assert.is_false(trees[1]:get("sample_" .. index).Enabled)
            assert.is_false(trees[1]:get("sample_" .. index).Selected)
         end
         window:close()
      end
   )
   busted.it("не очищает список предметов в его OnSelected", function()
      local window, trees = fixture()
      trees[1]:get("preview_item").choose("item")
      window:close()
   end)
   busted.it("не очищает список паков в его OnSelected", function()
      local window, trees, session = fixture()
      trees[1]:get("texturepack").choose("other")
      assert.are.equal("other", session:get_draft().texturepack)
      window:close()
   end)
   busted.it("не удаляет выбранную строку оверлея во время OnSelected", function()
      local window, trees, session = fixture()
      trees[2]:get("overlay").choose("c")
      assert.are.equal("c", session:get_draft().overlaypacks[1].name)
      assert.are.equal(3, #trees)
      assert.are.equal(0.7, trees[1]:get("overlay_list").BarScroll)
      window:close()
   end)
end)
