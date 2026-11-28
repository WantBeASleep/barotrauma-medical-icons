local runtime = {}
local state = require("limanchel.medical_icons.ui.state.state")
local samples = require("limanchel.medical_icons.ui.samples.samples")
local view = require("limanchel.medical_icons.ui.view.view")
local services = require("limanchel.medical_icons.services.services")

local App = {}
local App_mt = { __index = App }
local toggle_id = "limanchel.medical_icons.ui.pause"
local stop_id = "limanchel.medical_icons.ui.stop"

---@param self medical_icons.ui.App
local function choose_samples(self, preserve_item)
   local settings = self.session:get_draft()
   local names = {}
   for _, item in ipairs(self.services.registry.texturepacks[settings.texturepack].item_atlas) do
      names[#names + 1] = item.item
   end
   self.preview.samples = samples.choose(names, 5, self.random_index)
   if preserve_item then
      for _, name in ipairs(names) do
         if name == self.preview.item then
            return
         end
      end
      for _, name in ipairs(names) do
         if name == "antidama1" then
            self.preview.item = name
            return
         end
      end
      self.preview.item = names[1]
   else
      self.preview.item = self.preview.samples[1]
   end
end

---@param self medical_icons.ui.App
---@return medical_icons.ui.Callbacks
local function callbacks(self)
   return {
      apply = function()
         local ok, err = self.services.controller:apply(self.session:get_draft())
         if not ok then
            self.services.log("error", err:error())
            self.window:set_message("apply_failed", { error = err:error() })
            return
         end
         self.session:apply()
         self.startup_warning = nil
         self.window:set_message("applied")
      end,
      cancel = function()
         self:close()
      end,
      reset = function()
         local previous = self.session:get_draft().texturepack
         local settings = self.session:reset()
         if settings.texturepack ~= previous then
            choose_samples(self)
         end
         self.window:refresh()
         self.window:set_message("reset_done")
      end,
      workshop = function()
         self.services.open_url("https://steamcommunity.com/sharedfiles/filedetails/?id=3748775860")
      end,
      discussion = function()
         self.services.open_url(
            "https://steamcommunity.com/workshop/filedetails/discussion/3748775860/572668324079492274/"
         )
      end,
      texturepack_changed = function()
         choose_samples(self, true)
      end,
      select_item = function(name)
         local valid = false
         local settings = self.session:get_draft()
         for _, item in ipairs(self.services.registry.texturepacks[settings.texturepack].item_atlas) do
            valid = valid or item.item == name
         end
         assert(valid, "предмет не принадлежит выбранному текстурпаку")
         self.preview.item = name
         self.window:refresh_preview()
      end,
   }
end

function runtime.new(options)
   assert(type(options.mod_path) == "string", "нужен путь мода")
   return setmetatable({
      options = options,
      started = false,
      is_open = false,
      preview = { samples = {} },
      random_index = options.random_index or math.random,
   }, App_mt)
end

function App:start()
   if self.started then
      return
   end
   self.services = self.options.services or services.new(self.options.mod_path)
   self.started = true
   local ok, err = pcall(function()
      local loaded, warning = self.services.controller:start()
      self.startup_warning = warning
      if warning then
         self.services.log("warning", warning:error())
      end
      self.session = state.new(self.services.registry, self.services.settings:defaults(), loaded)
      local factory = self.options.view_factory or view.new
      self.window = factory({
         mod_path = self.options.mod_path,
         registry = self.services.registry,
         session = self.session,
         painter = self.services.painter,
         text = self.services.text,
         preview = self.preview,
         callbacks = callbacks(self),
      })
      self.services.add_command("medical_icons", self.services.text:get("command_help"), function()
         self:open()
      end)
      self.services.subscribe_stop(stop_id, function()
         self:stop()
      end)
      self.services.subscribe_toggle(toggle_id, function()
         if self.services.is_pause_open() then
            self.services.sync_entry(function()
               self:open()
            end)
         else
            self:close()
         end
      end)
      if self.services.is_pause_open() then
         self.services.sync_entry(function()
            self:open()
         end)
      end
   end)
   if not ok then
      local cleaned, cleanup_err = pcall(self.stop, self)
      if not cleaned then
         err = tostring(err) .. " / очистка: " .. tostring(cleanup_err)
      end
      error(err, 0)
   end
end

function App:open()
   assert(self.started, "runtime не запущен")
   if self.is_open then
      self:close()
   end
   self.services.ensure_pause()
   local parent = self.services.parent()
   if not parent then
      self.services.notify(self.services.text:get("menu_unavailable"))
      return
   end
   self.session:open()
   choose_samples(self)
   local ok, err = pcall(self.window.open, self.window, parent)
   if not ok then
      local cleaned, cleanup_err = pcall(self.window.close, self.window)
      if not cleaned then
         err = tostring(err) .. " / очистка: " .. tostring(cleanup_err)
      end
      error(err, 0)
   end
   self.is_open = true
   if self.startup_warning then
      self.window:set_message("startup_warning", { error = self.startup_warning:error() })
   end
end

function App:close()
   if self.window then
      self.window:close()
   end
   if self.session then
      self.session:cancel()
   end
   self.is_open = false
end

function App:stop()
   if not self.started then
      return
   end
   local errors = {}
   local function cleanup(action)
      local ok, err = pcall(action)
      if not ok then
         errors[#errors + 1] = tostring(err)
      end
   end
   cleanup(function()
      self:close()
   end)
   cleanup(function()
      self.services.remove_toggle(toggle_id)
   end)
   cleanup(function()
      self.services.remove_stop(stop_id)
   end)
   cleanup(function()
      self.services.remove_command("medical_icons")
   end)
   cleanup(function()
      self.services.remove_entry()
   end)
   cleanup(function()
      local _, err = self.services.controller:stop()
      if err then
         error(err:error(), 0)
      end
   end)
   cleanup(function()
      self.services.painter:dispose()
   end)
   self.started = false
   if #errors > 0 then
      local message = table.concat(errors, "\n")
      self.services.log("error", message)
      error(message, 0)
   end
end

return runtime
