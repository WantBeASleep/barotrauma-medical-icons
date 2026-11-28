local settings = {}

local goerrors = require("limanchel.pkg.goerrors.v0_1_0.goerrors")

local Settings = {}
local Settings_mt = { __index = Settings }
local storage_key = "medical-icons/settings.json"

---@param value any
---@return boolean
local function is_finite(value)
   return type(value) == "number" and value > -math.huge and value < math.huge
end

---@param value any
---@return boolean
local function is_integer(value)
   return is_finite(value) and value % 1 == 0
end

---@param layers any
---@return integer?, goerrors.Error?
local function count_layers(layers)
   if type(layers) ~= "table" then
      return nil, goerrors.new("Слои оверлеев должны быть массивом")
   end
   local count, maximum = 0, 0
   for index in pairs(layers) do
      if not is_integer(index) or index < 1 then
         return nil,
            goerrors.new("Индексы слоёв должны быть положительными целыми")
      end
      count = count + 1
      maximum = math.max(maximum, index)
   end
   if maximum ~= count then
      return nil, goerrors.new("Массив слоёв содержит пропуски")
   end
   return count
end

---@param value table
---@param allowed table<string, boolean>
---@return true?, goerrors.Error?
local function validate_fields(value, allowed)
   for name in pairs(value) do
      if not allowed[name] then
         return nil, goerrors.new("Неизвестное поле настроек: " .. tostring(name))
      end
   end
   return true
end

---@param registry medical_icons.ui.Registry
---@param layer any
---@return true?, goerrors.Error?
local function validate_layer(registry, layer)
   if type(layer) ~= "table" then
      return nil, goerrors.new("Слой должен быть объектом")
   end
   local valid, err = validate_fields(layer, { name = true, x = true, y = true, scale = true })
   if not valid then
      return nil, err
   end
   if type(layer.name) ~= "string" or not registry.overlaypacks[layer.name] then
      return nil, goerrors.new("Отсутствует набор оверлеев: " .. tostring(layer.name))
   end
   if not is_finite(layer.scale) or layer.scale < 0 or layer.scale > 3 then
      return nil,
         goerrors.new("Масштаб слоя должен быть конечным числом от 0 до 3")
   end
   if not is_integer(layer.x) or not is_integer(layer.y) then
      return nil,
         goerrors.new(
            "Координаты слоя должны быть конечными целыми числами"
         )
   end
   return true
end

function settings.validate(registry, value)
   assert(type(registry) == "table", "нужен реестр паков")
   if type(value) ~= "table" or value.version ~= 3 then
      return nil,
         goerrors.new("Неподдерживаемая версия настроек; требуется version=3")
   end
   local valid, field_error = validate_fields(value, { version = true, texturepack = true, overlaypacks = true })
   if not valid then
      return nil, field_error
   end
   if type(value.texturepack) ~= "string" or not registry.texturepacks[value.texturepack] then
      return nil, goerrors.new("Отсутствует текстурпак: " .. tostring(value.texturepack))
   end
   local count, err = count_layers(value.overlaypacks)
   if not count then
      return nil, err
   end
   for i = 1, count do
      local ok, layer_error = validate_layer(registry, value.overlaypacks[i])
      if not ok then
         return nil, goerrors.wrap("Слой " .. i, layer_error)
      end
   end
   return true
end

function settings.copy(value)
   local copied = { version = value.version, texturepack = value.texturepack, overlaypacks = {} }
   for i, layer in ipairs(value.overlaypacks) do
      copied.overlaypacks[i] = { name = layer.name, x = layer.x, y = layer.y, scale = layer.scale }
   end
   return copied
end

---@param names string[]
---@param packs table<string, table>
---@param preferred string
---@return string?
local function default_pack(names, packs, preferred)
   if packs[preferred] then
      return preferred
   end
   for _, name in ipairs(names) do
      if packs[name] then
         return name
      end
   end
   return nil
end

function settings.new(options)
   assert(type(options) == "table" and type(options.registry) == "table", "нужен реестр паков")
   assert(
      type(options.store) == "table"
         and type(options.store.load) == "function"
         and type(options.store.save) == "function",
      "нужно файловое хранилище"
   )
   assert(
      type(options.store.errors) == "table" and options.store.errors.not_found,
      "хранилище должно предоставлять errors.not_found"
   )
   assert(
      type(options.decode_json) == "function" and type(options.encode_json) == "function",
      "нужны JSON callbacks"
   )
   assert(
      options.read_legacy == nil or type(options.read_legacy) == "function",
      "read_legacy должен быть функцией"
   )
   return setmetatable({
      registry = options.registry,
      store = options.store,
      decode_json = options.decode_json,
      encode_json = options.encode_json,
      read_legacy = options.read_legacy,
   }, Settings_mt)
end

function Settings:defaults()
   local registry = self.registry
   local texturepack = default_pack(registry.texturepack_names, registry.texturepacks, "default")
   local overlaypack = default_pack(registry.overlaypack_names, registry.overlaypacks, "status_icons")
   local defaults = { version = 3, texturepack = texturepack, overlaypacks = {} }
   if overlaypack then
      defaults.overlaypacks[1] = { name = overlaypack, x = 0, y = 0, scale = 1 }
   end
   return defaults
end

---@param callback function
---@param argument any
---@param context string
---@return any, goerrors.Error?
local function call_json(callback, argument, context)
   local ok, result, err = pcall(callback, argument)
   if not ok then
      return nil, goerrors.wrap(context, goerrors.new(tostring(result)))
   end
   if err then
      return nil, goerrors.wrap(context, err)
   end
   return result
end

---@param self medical_icons.domain.SettingsStore
---@param content string
---@return medical_icons.domain.Settings?, goerrors.Error?
local function decode_settings(self, content)
   local value, err = call_json(self.decode_json, content, "Декодирование настроек JSON")
   if err then
      return nil, err
   end
   local valid, validation_error = settings.validate(self.registry, value)
   if not valid then
      return nil, validation_error
   end
   return settings.copy(value)
end

function Settings:load()
   local content, err = self.store.load(storage_key)
   local migrated = false
   if content == nil then
      if not goerrors.is(err, self.store.errors.not_found) then
         return self:defaults(), goerrors.wrap("Загрузка настроек", err)
      end
      if not self.read_legacy then
         return self:defaults()
      end
      content, err = self.read_legacy()
      if err then
         return self:defaults(), goerrors.wrap("Чтение прежних настроек", err)
      end
      if content == nil then
         return self:defaults()
      end
      migrated = true
   end
   local value, warning = decode_settings(self, content)
   if not value then
      return self:defaults(),
         goerrors.wrap(
            "Настройки не загружены; используются значения по умолчанию",
            warning
         )
   end
   if migrated then
      return value,
         goerrors.new(
            "Загружены прежние настройки; новый файл будет создан после применения"
         )
   end
   return value
end

function Settings:save(value)
   local valid, validation_error = settings.validate(self.registry, value)
   if not valid then
      return nil, validation_error
   end
   local content, encoding_error =
      call_json(self.encode_json, settings.copy(value), "Кодирование настроек JSON")
   if encoding_error then
      return nil, encoding_error
   end
   if type(content) ~= "string" then
      return nil, goerrors.new("Кодер настроек JSON должен вернуть строку")
   end
   local saved, err = self.store.save(storage_key, content)
   if not saved then
      return nil, goerrors.wrap("Сохранение настроек", err)
   end
   return true
end

return settings
