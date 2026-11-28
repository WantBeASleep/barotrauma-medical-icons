local busted = require("busted")
local assert = require("luassert")

local function create_app(fail_open, failures)
   failures = failures or {}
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
   local defaults = {
      version = 3,
      texturepack = "default",
      overlaypacks = {
         { name = "status_icons", x = 0, y = 0, scale = 1 },
      },
   }
   local accepted = failures.loaded or defaults
   local options_seen
   local services = {
      registry = registry,
      settings = {
         defaults = function()
            return defaults
         end,
      },
      controller = {
         start = function()
            return accepted, failures.warning
         end,
         apply = function(_, value)
            world.apply_calls = (world.apply_calls or 0) + 1
            if failures.apply then
               return nil, failures.apply
            end
            accepted = value
            return true
         end,
         stop = function()
            world.restored = true
            if failures.stop then
               return nil, failures.stop
            end
            return true
         end,
      },
      vector = function(x, y)
         return { X = x, Y = y }
      end,
      log = function(level, message)
         world.log = { level, message }
      end,
      show_error = function(message)
         world.startup_error = message
      end,
      notify = function(message)
         world.notification = message
      end,
      open_url = function(url)
         world.url = url
      end,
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
         if not failures.parent then
            return "parent"
         end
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
      services = not failures.factory and services or nil,
      menu_services = services,
      services_factory = function()
         if failures.factory then
            error("missing image backend")
         end
         return services
      end,
      random_index = function(low)
         world.random_calls = world.random_calls + 1
         return low
      end,
      view_factory = function(options)
         options_seen = options
         if failures.view_new then
            error("invalid layout")
         end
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
            set_message = function(_, key, values)
               world.message = { key, values }
            end,
         }
      end,
   })
   app:start()
   return app, world, function()
      return options_seen
   end
end

busted.describe("Жизненный цикл UI", function()
   busted.it(
      "повторный start после исправления причины сбрасывает ошибку",
      function()
         local failure = { factory = true }
         local app, world = create_app(false, failure)
         assert.is_string(app.startup_error)
         app:stop()
         failure.factory = false
         app:start()
         assert.is_nil(app.startup_error)
         assert.is_true(app.ready)
         app:open()
         assert.is_true(app.is_open)
         assert.are.equal(1, world.live_windows)
         app:stop()
      end
   )

   for _, failure in ipairs({ { factory = true }, { view_new = true } }) do
      busted.it(
         "сохраняет вход и показывает ошибку при отказе "
            .. (failure.factory and "C#" or "разметки"),
         function()
            local app, world = create_app(false, failure)
            assert.is_function(world.commands.medical_icons)
            world.pause = true
            world.toggles["limanchel.medical_icons.ui.pause"]()
            assert.is_function(world.entry)
            world.entry()
            assert.is_string(world.startup_error)
            assert.is_false(app.is_open)
            assert.are.equal(0, world.live_windows)
            if failure.view_new then
               assert.is_true(world.restored)
               assert.are.equal(0, world.textures)
            end
            app:stop()
            assert.are.same({ foreign = true }, world.commands)
            assert.are.same({ foreign = true }, world.stops)
            assert.are.same({ foreign = true }, world.toggles)
         end
      )
   end

   busted.it("отказ восстановления не мешает освобождению UI", function()
      local err = {
         error = function()
            return "restore failed"
         end,
      }
      local app, world = create_app(false, { stop = err })
      app:open()
      assert.has_error(function()
         app:stop()
      end, "restore failed")
      assert.are.equal(0, world.live_windows)
      assert.are.equal(0, world.textures)
      assert.are.same({ foreign = true }, world.commands)
      assert.are.same({ "error", "restore failed" }, world.log)
   end)
   busted.it("загрузка сохраняет настройки и предупреждение", function()
      local loaded = { version = 3, texturepack = "other", overlaypacks = {} }
      local warning = {
         error = function()
            return "load failed"
         end,
      }
      local app, world, options = create_app(false, { loaded = loaded, warning = warning })
      app:open()
      assert.are.equal("other", options().session:get_draft().texturepack)
      assert.are.same({ "startup_warning", { error = "load failed" } }, world.message)
      assert.are.same({ "warning", "load failed" }, world.log)
      app:stop()
      assert.is_true(world.restored)
   end)

   busted.it("отказ Apply не меняет принятое состояние", function()
      local err = {
         error = function()
            return "disk full"
         end,
      }
      local app, world, options = create_app(false, { apply = err })
      app:open()
      options().session:set_texturepack("other")
      options().callbacks.apply()
      assert.are.same({ "apply_failed", { error = "disk full" } }, world.message)
      assert.are.same({ "error", "disk full" }, world.log)
      app:close()
      app:open()
      assert.are.equal("default", options().session:get_draft().texturepack)
      app:stop()
   end)

   busted.it("команда без меню сообщает условие открытия", function()
      local app, world = create_app(false, { parent = true })
      world.commands.medical_icons()
      assert.are.equal("menu_unavailable", world.notification)
      assert.are.equal(0, world.live_windows)
      app:stop()
   end)

   busted.it("ссылки открывают страницы Workshop", function()
      local app, world, options = create_app()
      options().callbacks.workshop()
      assert.are.equal("https://steamcommunity.com/sharedfiles/filedetails/?id=3748775860", world.url)
      options().callbacks.discussion()
      assert.are.equal(
         "https://steamcommunity.com/workshop/filedetails/discussion/3748775860/572668324079492274/",
         world.url
      )
      app:stop()
   end)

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
