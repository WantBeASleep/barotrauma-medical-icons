local errors = require("limanchel.pkg.goerrors.v0_1_0.goerrors")
local images = {}
local native = require("limanchel.medical_icons.csharp.native.native")

local function native_api()
   return native.get("MedicalIcons.V21.Images.ImageBackend")
end

local function protect(action)
   local ok, value = pcall(action)
   if not ok then
      return nil, errors.new(tostring(value))
   end
   return value
end

function images.new(options)
   assert(type(options.encode_json) == "function", "нужен кодировщик JSON")
   local api = options.api or native_api()
   local backend = {}
   function backend.fingerprint(plan)
      return protect(function()
         return api.Fingerprint(options.encode_json(plan))
      end)
   end
   function backend.compose(plan, path)
      return protect(function()
         return api.Compose(options.encode_json(plan), path)
      end)
   end
   function backend.exists(path)
      return protect(function()
         return api.Exists(path)
      end)
   end
   return backend
end

return images
