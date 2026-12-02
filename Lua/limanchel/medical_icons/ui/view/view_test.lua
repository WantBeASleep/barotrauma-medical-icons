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
         Rect = { Y = 0 },
         BarScroll = 0.7,
         clears = 0,
         names = {},
         labels = {},
      }
      function object.ClearChildren()
         assert.is_not.equal(active, object, "очистка dropdown внутри его OnSelected")
         object.clears = object.clears + 1
         object.names = {}
         object.labels = {}
      end
      function object.AddItem(label, name)
         object.names[#object.names + 1] = name
         object.labels[name] = label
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
         gui = { Style = {}, Scale = 1 },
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

busted.describe("Выбор в нативных dropdown", function()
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
