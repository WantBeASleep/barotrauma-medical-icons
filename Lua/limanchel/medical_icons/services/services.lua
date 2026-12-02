local services = {}
local catalog = require("limanchel.medical_icons.catalog.catalog")
local renderer = require("limanchel.medical_icons.ui.renderer.renderer")
local menu_adapter = require("limanchel.medical_icons.ui.menu_adapter.menu_adapter")
local settings = require("limanchel.medical_icons.domain.settings.settings")
local persistence = require("limanchel.medical_icons.persistence.persistence")
local images = require("limanchel.medical_icons.csharp.images.images")
local composition = require("limanchel.medical_icons.composition.composition")
local application = require("limanchel.medical_icons.application.application")
local game_adapter = require("limanchel.medical_icons.game_adapter.game_adapter")
local appearance = require("limanchel.medical_icons.appearance.appearance")
local controller = require("limanchel.medical_icons.controller.controller")

local native = require("limanchel.medical_icons.csharp.native.native")

function services.new(mod_path, menu)
   menu = menu or menu_adapter.new()
   local instance = { log = menu.log, notify = menu.notify, open_url = menu.open_url, text = menu.text }
   local save_util = native.get("MedicalIcons.V21.Platform.ClientPlatform")
   local function decode_json(content)
      return json.parse(content)
   end
   local function encode_json(value)
      return json.serialize(value)
   end
   local image_api = native.get("MedicalIcons.V21.Images.ImageBackend")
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
   local text_files = native.get("Limanchel.Pkg.Filestore.V0_1_0.FileBackend")
   local paths = {
      save_path = text_files.GetFullPath(Game.SaveFolder),
      default_save_path = text_files.GetFullPath(save_util.DefaultSaveFolder),
      api = text_files,
   }
   local migrated, migration_err = persistence.migrate(paths)
   if not migrated then
      error(migration_err:error(), 0)
   end
   instance.settings = settings.new({
      registry = instance.registry,
      store = persistence.new(),
      decode_json = decode_json,
      encode_json = encode_json,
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
   return instance
end

return services
