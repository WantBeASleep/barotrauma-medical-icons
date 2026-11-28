local application = {}
local goerrors = require("limanchel.pkg.goerrors.v0_1_0.goerrors")
local App = {}
local App_mt = { __index = App }
local created_hook_id = "limanchel.medical_icons.v21.item_created"
local removed_hook_id = "limanchel.medical_icons.v21.item_removed"

---@param index table
---@param atlas table
---@param identifier string
---@param seen table
---@return table?
local function resolve(index, atlas, identifier, seen)
   if atlas[identifier] then
      return atlas[identifier]
   end
   if seen[identifier] then
      return
   end
   seen[identifier] = true
   local prefab = index[identifier]
   if prefab and prefab.variant_of ~= "" and prefab.variant_of then
      return resolve(index, atlas, prefab.variant_of, seen)
   end
end

---@param path string
---@param metadata table
---@param prefix string
---@return table
local function sprite_spec(path, metadata, prefix)
   return {
      path = path,
      rect = {
         x = metadata[prefix .. "_x"],
         y = metadata[prefix .. "_y"],
         width = metadata[prefix .. "_width"],
         height = metadata[prefix .. "_height"],
      },
      origin = { x = 0.5, y = 0.5 },
      offset = { x = 0, y = 0 },
      rotation = 0,
      depth = 0.6,
   }
end

---@param self medical_icons.Application
---@param item any
---@param changes table
---@param pack string?
---@param metadata table?
local function write_holdable(self, item, changes, pack, metadata)
   local current = self.game.read_holdable(item)
   if not current then
      self.original_holdables[item] = nil
      return
   end
   local saved = self.original_holdables[item]
   local desired = metadata and self.appearance.get(pack, metadata)
   if not desired and not saved then
      return
   end
   if not saved then
      saved = { value = current }
      self.original_holdables[item] = saved
   end
   changes[#changes + 1] = function()
      self.game.write_holdable(item, current)
   end
   self.game.write_holdable(item, desired or saved.value)
end

---@param changes table
---@param cause any
---@return nil, goerrors.Error
local function rollback(changes, cause)
   local reasons = { goerrors.new(tostring(cause)) }
   for index = #changes, 1, -1 do
      local ok, err = pcall(changes[index])
      if not ok then
         reasons[#reasons + 1] = goerrors.new(tostring(err))
      end
   end
   return nil,
      goerrors.wrap(
         "Не удалось применить внешний вид; выполнен откат",
         table.unpack(reasons)
      )
end

function application.new(options)
   return setmetatable({
      registry = options.registry,
      game = options.game,
      appearance = options.appearance,
      original_sprites = {},
      original_holdables = {},
      active_metadata = {},
      active_pack = nil,
      subscribed_created = false,
      subscribed_removed = false,
   }, App_mt)
end

---@private
function App:created(item)
   local metadata = self.active_metadata[self.game.item_id(item)]
   if not metadata then
      return
   end
   local changes = {}
   local ok, err = pcall(write_holdable, self, item, changes, self.active_pack, metadata)
   if not ok then
      local _, failure = rollback(changes, err)
      self.game.report_error(failure)
   end
end

function App:apply(artifact)
   local pack = self.registry.texturepacks[artifact.texturepack]
   if not pack then
      return nil, goerrors.new("Неизвестный текстурпак")
   end
   local enumerated, prefabs = pcall(self.game.list_prefabs)
   if not enumerated then
      return nil, goerrors.new("Не удалось прочитать предметы: " .. tostring(prefabs))
   end
   local index, atlas = {}, {}
   for _, prefab in ipairs(prefabs) do
      index[prefab.id] = prefab
   end
   for _, metadata in ipairs(pack.item_atlas) do
      atlas[metadata.item] = metadata
   end
   local selected = {}
   for _, prefab in ipairs(prefabs) do
      selected[prefab.id] = resolve(index, atlas, prefab.id, {})
   end
   local changes = {}
   local ok, err = pcall(function()
      if not self.subscribed_removed then
         self.game.subscribe_removed(removed_hook_id, function(item)
            self.original_holdables[item] = nil
         end)
         self.subscribed_removed = true
      end
      if not self.subscribed_created then
         self.game.subscribe_created(created_hook_id, function(item)
            self:created(item)
         end)
         self.subscribed_created = true
      end
      local before = {}
      for _, prefab in ipairs(prefabs) do
         if selected[prefab.id] or self.original_sprites[prefab.id] then
            local current = self.game.read_sprites(prefab)
            before[prefab.id] = current
            if not self.original_sprites[prefab.id] then
               self.original_sprites[prefab.id] = { prefab = prefab, value = current }
            end
         end
      end
      for _, prefab in ipairs(prefabs) do
         local metadata, saved = selected[prefab.id], self.original_sprites[prefab.id]
         if metadata or saved then
            local current = before[prefab.id]
            local desired = metadata
                  and {
                     icon = sprite_spec(artifact.icon_atlas_path, metadata, "icon"),
                     world = sprite_spec(pack.sprites_path, metadata, "sprite"),
                  }
               or saved.value
            changes[#changes + 1] = function()
               self.game.write_sprites(prefab, current)
            end
            self.game.write_sprites(prefab, desired)
         end
      end
      local items, visited = self.game.list_items(), {}
      for _, item in ipairs(items) do
         visited[item] = true
         write_holdable(self, item, changes, artifact.texturepack, selected[self.game.item_id(item)])
      end
      for item in pairs(self.original_holdables) do
         if not visited[item] then
            write_holdable(self, item, changes, nil, nil)
         end
      end
   end)
   if not ok then
      return rollback(changes, err)
   end
   self.active_metadata, self.active_pack = selected, artifact.texturepack
   return true
end

function App:restore()
   local changes = {}
   local ok, err = pcall(function()
      for _, saved in pairs(self.original_sprites) do
         local current = self.game.read_sprites(saved.prefab)
         changes[#changes + 1] = function()
            self.game.write_sprites(saved.prefab, current)
         end
         self.game.write_sprites(saved.prefab, saved.value)
      end
      for item in pairs(self.original_holdables) do
         write_holdable(self, item, changes, nil, nil)
      end
   end)
   if not ok then
      return rollback(changes, err)
   end
   self.active_metadata, self.active_pack = {}, nil
   return true
end

---@param reasons goerrors.Error[]
---@param context string
---@param action function
---@vararg any
---@return boolean
local function cleanup(reasons, context, action, ...)
   local ok, err = pcall(action, ...)
   if not ok then
      reasons[#reasons + 1] = goerrors.wrap(context, goerrors.new(tostring(err)))
   end
   return ok
end

function App:stop()
   local reasons = {}
   self.active_metadata, self.active_pack = {}, nil
   for id, saved in pairs(self.original_sprites) do
      if
         cleanup(
            reasons,
            "Восстановление Sprite " .. id,
            self.game.write_sprites,
            saved.prefab,
            saved.value
         )
      then
         self.original_sprites[id] = nil
      end
   end
   for item, saved in pairs(self.original_holdables) do
      if
         cleanup(
            reasons,
            "Восстановление удержания",
            self.game.write_holdable,
            item,
            saved.value
         )
      then
         self.original_holdables[item] = nil
      end
   end
   if
      self.subscribed_created
      and cleanup(reasons, "Отписка item.created", self.game.unsubscribe_created, created_hook_id)
   then
      self.subscribed_created = false
   end
   if
      self.subscribed_removed
      and cleanup(reasons, "Отписка item.removed", self.game.unsubscribe_removed, removed_hook_id)
   then
      self.subscribed_removed = false
   end
   if #reasons > 0 then
      return nil,
         goerrors.wrap(
            "Не удалось полностью остановить внешний вид",
            table.unpack(reasons)
         )
   end
   return true
end

return application
