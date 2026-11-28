local services = {}
local catalog = require("limanchel.medical_icons.ui.catalog.catalog")
local renderer = require("limanchel.medical_icons.ui.renderer.renderer")
local localization = require("limanchel.medical_icons.ui.localization.localization")
local pause_entry = require("limanchel.medical_icons.ui.pause_entry.pause_entry")
local settings = require("limanchel.medical_icons.domain.settings.settings")
local persistence = require("limanchel.medical_icons.persistence.persistence")
local images = require("limanchel.medical_icons.csharp.images.images")
local composition = require("limanchel.medical_icons.composition.composition")
local application = require("limanchel.medical_icons.application.application")
local game_adapter = require("limanchel.medical_icons.game_adapter.game_adapter")
local appearance = require("limanchel.medical_icons.appearance.appearance")
local controller = require("limanchel.medical_icons.controller.controller")

local function static(name)
   LuaUserData.RegisterType(name)
   return LuaUserData.CreateStatic(name)
end

function services.new(mod_path)
   local logger = require("limanchel.pkg.logger.v0_1_0.logger")
   local debug_console = static("Barotrauma.DebugConsole")
   local tool_box = static("Barotrauma.ToolBox")
   local save_util = static("Barotrauma.SaveUtil")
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
      tool_box.OpenFileWithShell(url)
   end
   local function decode_json(content)
      return json.parse(content)
   end
   local function encode_json(value)
      return json.serialize(value)
   end
   local image_api = static("MedicalIcons.V21.Images.ImageBackend")
   instance.registry = catalog
      .new({
         mod_path = mod_path,
         read_text = function(path)
            if File.Exists(path) then
               return File.Read(path)
            end
         end,
         decode_json = decode_json,
         read_image_size = function(path)
            return decode_json(image_api.GetImageDimensions(path))
         end,
      })
      :load()
   local text_files = static("MedicalIcons.V21.Files.TextFiles")
   local paths = {
      save_path = text_files.GetFullPath(Game.SaveFolder),
      default_save_path = text_files.GetFullPath(save_util.DefaultSaveFolder),
      api = text_files,
   }
   instance.settings = settings.new({
      registry = instance.registry,
      store = persistence.new(paths),
      decode_json = decode_json,
      encode_json = encode_json,
      read_legacy = persistence.legacy_reader(paths),
   })
   instance.controller = controller.new({
      registry = instance.registry,
      settings = instance.settings,
      composer = composition.new({
         registry = instance.registry,
         backend = images.new({ encode_json = encode_json }),
         cache_path = paths.save_path .. "/ModFiles/medical-icons/atlases",
      }),
      applicator = application.new({
         registry = instance.registry,
         appearance = appearance,
         game = game_adapter.new(function(err)
            instance.log("error", err:error())
         end),
      }),
   })
   instance.painter = renderer.new(instance.registry)
   instance.text = localization.new(function(key)
      return text_manager.Get(key)
   end)
   local entry = pause_entry.new({
      gui = GUI,
      vector = Vector2,
      is_type = LuaUserData.IsTargetType,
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

return services
