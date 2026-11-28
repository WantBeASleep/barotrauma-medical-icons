local menu_adapter = {}
local native = require("limanchel.medical_icons.csharp.native.native")
local localization = require("limanchel.medical_icons.ui.localization.localization")
local pause_entry = require("limanchel.medical_icons.ui.pause_entry.pause_entry")

local function static(name)
   LuaUserData.RegisterType(name)
   return LuaUserData.CreateStatic(name)
end

function menu_adapter.new()
   local logger = require("limanchel.pkg.logger.v0_1_0.logger")
   local debug_console = static("Barotrauma.DebugConsole")
   local text_manager = static("Barotrauma.TextManager")
   local log = logger.new({
      level = "info",
      prefixes = { "MedicalIcons", "2.1" },
      write = function(line, color)
         debug_console.NewMessage(line, color)
      end,
   })
   local instance = {}
   function instance.log(level, message)
      log[level](log, message)
   end
   function instance.notify(message)
      log:warning(message)
   end
   function instance.open_url(url)
      native.get("MedicalIcons.V21.Platform.ClientPlatform").OpenUrl(url)
   end
   instance.text = localization.new(function(key)
      return text_manager.Get(key)
   end)
   local error_box
   local function close_error()
      if error_box then
         error_box.Close()
         error_box = nil
      end
   end
   function instance.show_error(detail)
      instance.log("error", detail)
      close_error()
      if GUI.PauseMenuOpen then
         GUI.TogglePauseMenu()
      end
      error_box = GUI.MessageBox("Medical Icons", instance.text:get("startup_failed", { error = detail }))
   end
   local identifier = static("Barotrauma.Identifier")
   local entry = pause_entry.new({
      gui = GUI,
      vector = Vector2,
      color = Color,
      point = Point,
      is_type = LuaUserData.IsTargetType,
      text_equals = function(left, right)
         return identifier(left).Equals(identifier(right))
      end,
      resume_text = function()
         return tostring(text_manager.Get("PauseMenuResume").Value)
      end,
   })
   function instance.ensure_pause()
      if not GUI.PauseMenuOpen then
         GUI.TogglePauseMenu()
      end
   end
   function instance.is_pause_open()
      return GUI.PauseMenuOpen
   end
   function instance.parent()
      return GUI.PauseMenu and GUI.PauseMenu.RectTransform
   end
   function instance.sync_entry(callback)
      entry:sync(callback)
   end
   function instance.remove_entry()
      entry:remove()
      close_error()
   end
   function instance.add_command(name, help, callback)
      Game.AddCommand(name, help, callback)
   end
   function instance.remove_command(name)
      Game.RemoveCommand(name)
   end
   function instance.subscribe_toggle(id, callback)
      Hook.Patch(id, "Barotrauma.GUI", "TogglePauseMenu", {}, callback, Hook.HookMethodType.After)
   end
   function instance.remove_toggle(id)
      Hook.RemovePatch(id, "Barotrauma.GUI", "TogglePauseMenu", {}, Hook.HookMethodType.After)
   end
   function instance.subscribe_stop(id, callback)
      Hook.Add("stop", id, callback)
   end
   function instance.remove_stop(id)
      Hook.Remove("stop", id)
   end
   return instance
end

return menu_adapter
