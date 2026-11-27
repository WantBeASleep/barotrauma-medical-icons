local busted = require("busted")
local assert = require("luassert")

local function create_app(fail_open)
   local loaded, runtime = pcall(require, "limanchel.medical_icons.ui.runtime.runtime")
   assert.is_true(loaded, tostring(runtime))
   local world = {
      live_windows = 0,
      textures = 1,
      pause = false,
      random_calls = 0,
      commands = { foreign = true },
      toggles = { foreign = true },
      stops = { foreign = true },
   }
   local registry = {
      texturepack_names = { "default", "other" },
      overlaypack_names = { "status_icons" },
      texturepacks = {
         default = { item_atlas = { { item = "a" }, { item = "b" }, { item = "c" } } },
         other = { item_atlas = { { item = "d" }, { item = "e" } } },
      },
      overlaypacks = { status_icons = {} },
   }
   local options_seen
   local services = {
      registry = registry,
      painter = {
         dispose = function()
            world.textures = 0
         end,
      },
      text = {
         get = function(_, key)
            return key
         end,
      },
      ensure_pause = function()
         world.pause = true
      end,
      is_pause_open = function()
         return world.pause
      end,
      parent = function()
         return "parent"
      end,
      sync_entry = function(callback)
         world.entry = callback
      end,
      remove_entry = function()
         world.entry = nil
      end,
      add_command = function(name, _, callback)
         world.commands[name] = callback
      end,
      remove_command = function(name)
         world.commands[name] = nil
      end,
      subscribe_toggle = function(id, callback)
         world.toggles[id] = callback
      end,
      remove_toggle = function(id)
         world.toggles[id] = nil
      end,
      subscribe_stop = function(id, callback)
         world.stops[id] = callback
      end,
      remove_stop = function(id)
         world.stops[id] = nil
      end,
   }
   local app = runtime.new({
      mod_path = "/test",
      services = services,
      random_index = function(low)
         world.random_calls = world.random_calls + 1
         return low
      end,
      view_factory = function(options)
         options_seen = options
         local active = false
         return {
            open = function()
               if not active then
                  world.live_windows = world.live_windows + 1
               end
               active = true
               if fail_open then
                  error("build failed")
               end
            end,
            close = function()
               if active then
                  world.live_windows = world.live_windows - 1
               end
               active = false
            end,
            refresh = function() end,
            refresh_preview = function() end,
            set_message = function() end,
         }
      end,
   })
   app:start()
   return app, world, function()
      return options_seen
   end
end

busted.describe("Жизненный цикл UI", function()
   busted.it("сохраняет общий предмет при смене текстурпака", function()
      local app, _, options = create_app()
      app:open()
      options().registry.texturepacks.other.item_atlas = { { item = "d" }, { item = "c" } }
      options().callbacks.select_item("c")
      options().session:set_texturepack("other")
      options().callbacks.texturepack_changed()
      assert.are.equal("c", options().preview.item)
      app:stop()
   end)

   busted.it("запускается из активного манифеста LuaCs", function()
      local handle = assert(io.open("ModConfig.xml", "r"))
      local manifest = handle:read("*a"):gsub("<!%-%-.-%-%->", "")
      handle:close()
      local found = false
      for entry in manifest:gmatch("<Lua%s+([^>]+)") do
         if
            entry:match("File=\"%%ModDir%%/Lua/Autorun/medical_icons_ui.lua\"") and entry:match("IsAutorun=\"true\"")
         then
            found = true
         end
      end
      assert.is_true(
         found,
         "LuaCs должен запускать новую точку входа через ModConfig"
      )
   end)
   busted.it(
      "повторное открытие оставляет одно окно, остановка не трогает чужие регистрации",
      function()
         local app, world = create_app()
         app:open()
         app:open()
         assert.are.equal(1, world.live_windows)
         app:stop()
         app:stop()
         assert.are.equal(0, world.live_windows)
         assert.are.equal(0, world.textures)
         assert.are.same({ foreign = true }, world.commands)
         assert.are.same({ foreign = true }, world.toggles)
         assert.are.same({ foreign = true }, world.stops)
      end
   )

   busted.it(
      "выбор предмета и изменения слоя не перетасовывают образцы",
      function()
         local app, world, options = create_app()
         app:open()
         local calls = world.random_calls
         local preview = options().preview
         assert.are.same({ "a", "b", "c" }, preview.samples)
         options().callbacks.select_item("c")
         options().session:set_transform(1, 2, 10, 15)
         assert.are.equal("c", preview.item)
         assert.are.same({ "a", "b", "c" }, preview.samples)
         assert.are.equal(calls, world.random_calls)
         options().session:set_texturepack("other")
         options().callbacks.texturepack_changed()
         assert.are.same({ "d", "e" }, preview.samples)
         assert.are.equal("d", preview.item)
         app:stop()
      end
   )

   busted.it(
      "неприменённый сброс не отменяет ранее принятое состояние",
      function()
         local app, _, options = create_app()
         app:open()
         options().session:set_texturepack("other")
         options().callbacks.texturepack_changed()
         options().callbacks.apply()
         options().callbacks.reset()
         options().callbacks.cancel()
         app:open()
         assert.are.equal("other", options().session:get_draft().texturepack)
         app:stop()
      end
   )

   busted.it(
      "не оставляет частичное окно после ошибки построения",
      function()
         local app, world = create_app(true)
         assert.has_error(function()
            app:open()
         end, "build failed")
         assert.are.equal(0, world.live_windows)
         app:stop()
      end
   )

   busted.it(
      "серверная точка входа не загружает клиентские компоненты",
      function()
         -- Здесь штатный loadfile Lua 5.2; сгенерированный std LuaCs не описывает его параметры.
         -- selene: allow(incorrect_standard_library_use)
         local chunk, err = loadfile("Lua/Autorun/medical_icons_ui.lua", "t", { CLIENT = false })
         local ok, detail = pcall(function()
            assert.is_function(chunk, tostring(err))
            chunk("/mod")
         end)
         assert.is_true(ok, tostring(detail))
      end
   )
end)
