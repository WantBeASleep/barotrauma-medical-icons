local runtime = {}
local catalog = require("limanchel.medical_icons.ui.catalog.catalog")
local state = require("limanchel.medical_icons.ui.state.state")
local samples = require("limanchel.medical_icons.ui.samples.samples")
local renderer = require("limanchel.medical_icons.ui.renderer.renderer")
local localization = require("limanchel.medical_icons.ui.localization.localization")
local view = require("limanchel.medical_icons.ui.view.view")

local App = {}
local App_mt = { __index = App }
local toggle_id = "limanchel.medical_icons.ui.pause"
local stop_id = "limanchel.medical_icons.ui.stop"
local button_tag = "MedicalIconsMenuButton"

---@param mod_path string
---@return table
local function native_services(mod_path)
   local services = {}
   services.registry = catalog
      .new({
         mod_path = mod_path,
         read_text = function(path)
            if File.Exists(path) then
               return File.Read(path)
            end
         end,
         decode_json = function(content)
            return json.parse(content)
         end,
      })
      :load()
   services.painter = renderer.new(services.registry)
   local text_manager = LuaUserData.CreateStatic("Barotrauma.TextManager")
   services.text = localization.new(function(key)
      return text_manager.Get(key)
   end)

   function services.ensure_pause()
      if not GUI.PauseMenuOpen then
         GUI.TogglePauseMenu()
      end
   end
   function services.is_pause_open()
      return GUI.PauseMenuOpen
   end
   function services.parent()
      return GUI.PauseMenu and GUI.PauseMenu.RectTransform
   end
   function services.sync_entry(callback)
      if not GUI.PauseMenu then
         return
      end
      local list = GUI.PauseMenu.FindChild("PauseMenuList")
      if not list then
         return
      end
      local existing = GUI.PauseMenu.FindChild(button_tag)
      if existing then
         services.button = existing
      else
         services.button = GUI.Button(
            GUI.RectTransform(Vector2(1, 0.1), list.RectTransform),
            "Medical Icons",
            GUI.Alignment.Center,
            "GUIButtonSmall"
         )
         services.button.UserData = button_tag
      end
      services.button.OnClicked = function()
         callback()
         return true
      end
   end
   function services.remove_entry()
      if services.button then
         services.button.RemoveFromGUIUpdateList(true)
         services.button.Visible = false
         services.button.RectTransform.Parent = nil
         services.button = nil
      end
   end
   function services.add_command(name, help, callback)
      Game.AddCommand(name, help, callback)
   end
   function services.remove_command(name)
      Game.RemoveCommand(name)
   end
   function services.subscribe_toggle(id, callback)
      Hook.Patch(id, "Barotrauma.GUI", "TogglePauseMenu", {}, callback, Hook.HookMethodType.After)
   end
   function services.remove_toggle(id)
      Hook.RemovePatch(id, "Barotrauma.GUI", "TogglePauseMenu", {}, Hook.HookMethodType.After)
   end
   function services.subscribe_stop(id, callback)
      Hook.Add("stop", id, callback)
   end
   function services.remove_stop(id)
      Hook.Remove("stop", id)
   end
   return services
end

---@param registry medical_icons.ui.Registry
---@return medical_icons.ui.Settings
local function default_settings(registry)
   local texturepack = registry.texturepacks.default and "default" or registry.texturepack_names[1]
   assert(texturepack, "каталог текстурпаков пуст")
   local overlay = registry.overlaypacks.status_icons and "status_icons" or registry.overlaypack_names[1]
   return {
      version = 3,
      texturepack = texturepack,
      overlaypacks = overlay and { { name = overlay, x = 0, y = 0, scale = 1 } } or {},
   }
end

---@param self medical_icons.ui.App
local function choose_samples(self)
   local settings = self.session:get_draft()
   local names = {}
   for _, item in ipairs(self.services.registry.texturepacks[settings.texturepack].item_atlas) do
      names[#names + 1] = item.item
   end
   self.preview.samples = samples.choose(names, 5, self.random_index)
   self.preview.item = self.preview.samples[1]
end

---@param self medical_icons.ui.App
---@return medical_icons.ui.Callbacks
local function callbacks(self)
   return {
      apply = function()
         self.session:apply()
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
         self.window:set_message("workshop_stub")
      end,
      discussion = function()
         self.window:set_message("discussion_stub")
      end,
      texturepack_changed = function()
         choose_samples(self)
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
   self.services = self.options.services or native_services(self.options.mod_path)
   self.started = true
   local ok, err = pcall(function()
      self.session = state.new(self.services.registry, default_settings(self.services.registry))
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
   local parent = assert(self.services.parent(), "меню паузы не создано")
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
      self.services.painter:dispose()
   end)
   self.started = false
   if #errors > 0 then
      error(table.concat(errors, "\n"), 0)
   end
end

return runtime
