local controller = {}
local settings = require("limanchel.medical_icons.domain.settings.settings")
local goerrors = require("limanchel.pkg.goerrors.v0_1_0.goerrors")
local Controller = {}
local Controller_mt = { __index = Controller }

function controller.new(options)
   return setmetatable({
      registry = options.registry,
      settings = options.settings,
      composer = options.composer,
      applicator = options.applicator,
      accepted = nil,
      artifact = nil,
   }, Controller_mt)
end

function Controller:start()
   local loaded, warning = self.settings:load()
   self.accepted = settings.copy(loaded)
   local artifact, build_err = self.composer:build(loaded)
   if not artifact then
      return settings.copy(loaded), build_err
   end
   local ok, apply_err = self.applicator:apply(artifact)
   if not ok then
      return settings.copy(loaded), apply_err
   end
   self.artifact = artifact
   return settings.copy(loaded), warning
end

function Controller:get_accepted()
   assert(self.accepted, "контроллер не запущен")
   return settings.copy(self.accepted)
end

function Controller:apply(value)
   local valid, validation_err = settings.validate(self.registry, value)
   if not valid then
      return nil, validation_err
   end
   local artifact, build_err = self.composer:build(value)
   if not artifact then
      return nil, build_err
   end
   local applied, apply_err = self.applicator:apply(artifact)
   if not applied then
      return nil, apply_err
   end
   local saved, save_err = self.settings:save(settings.copy(value))
   if not saved then
      local restored, restore_err
      if self.artifact then
         restored, restore_err = self.applicator:apply(self.artifact)
      else
         restored, restore_err = self.applicator:restore()
      end
      if not restored then
         return nil, goerrors.wrap("Сохранение и откат не завершены", save_err, restore_err)
      end
      return nil, save_err
   end
   self.artifact, self.accepted = artifact, settings.copy(value)
   return true
end

function Controller:stop()
   return self.applicator:stop()
end

return controller
