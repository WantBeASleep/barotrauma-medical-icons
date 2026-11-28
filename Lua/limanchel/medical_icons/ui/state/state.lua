local state = {}
local settings_schema = require("limanchel.medical_icons.domain.settings.settings")

local Session = {}
local Session_mt = { __index = Session }
local positions = {
   ["top-left"] = { 0, 0 },
   ["top-right"] = { 64, 0 },
   ["bottom-left"] = { 0, 64 },
   ["bottom-right"] = { 64, 64 },
}

---@param settings medical_icons.domain.Settings
---@return medical_icons.domain.Settings
local function copy(settings)
   local result = { version = settings.version, texturepack = settings.texturepack, overlaypacks = {} }
   for index, layer in ipairs(settings.overlaypacks) do
      result.overlaypacks[index] = { name = layer.name, scale = layer.scale, x = layer.x, y = layer.y }
   end
   return result
end

---@param self medical_icons.ui.Session
---@param index integer
---@return medical_icons.domain.OverlaySetting
local function get_layer(self, index)
   assert(type(index) == "number" and index % 1 == 0, "индекс слоя должен быть целым")
   return assert(self.draft.overlaypacks[index], "слой отсутствует")
end

---@param value number
---@param maximum number
---@param integer boolean
local function validate_coordinate(value, maximum, integer)
   assert(
      type(value) == "number"
         and value == value
         and value ~= math.huge
         and value ~= -math.huge
         and (maximum == nil or (value >= 0 and value <= maximum)),
      "значение вне диапазона"
   )
   assert(not integer or value % 1 == 0, "координата должна быть целой")
end

function state.new(registry, defaults, accepted)
   local valid, err = settings_schema.validate(registry, defaults)
   assert(valid, err and err:error())
   valid, err = settings_schema.validate(registry, accepted or defaults)
   assert(valid, err and err:error())
   assert(
      registry.texturepacks[defaults.texturepack],
      "неизвестный текстурпак по умолчанию"
   )
   local self = setmetatable({
      registry = registry,
      defaults = copy(defaults),
      accepted = copy(accepted or defaults),
      draft = copy(accepted or defaults),
   }, Session_mt)
   for _, layer in ipairs(self.draft.overlaypacks) do
      assert(registry.overlaypacks[layer.name], "неизвестный набор")
      validate_coordinate(layer.scale, 3, false)
      validate_coordinate(layer.x, nil, true)
      validate_coordinate(layer.y, nil, true)
   end
   return self
end

function state.get_position(layer)
   for name, point in pairs(positions) do
      if layer.x == point[1] and layer.y == point[2] then
         return name
      end
   end
   return "custom"
end

function Session:open()
   self.draft = copy(self.accepted)
   return self:get_draft()
end

function Session:get_draft()
   return copy(self.draft)
end

function Session:set_texturepack(name)
   assert(self.registry.texturepacks[name], "неизвестный текстурпак")
   self.draft.texturepack = name
end

function Session:add_overlay()
   for _, name in ipairs(self.registry.overlaypack_names) do
      local used = false
      for _, layer in ipairs(self.draft.overlaypacks) do
         used = used or layer.name == name
      end
      if not used then
         self.draft.overlaypacks[#self.draft.overlaypacks + 1] = { name = name, scale = 1, x = 0, y = 0 }
         return true
      end
   end
   return false
end

function Session:remove_overlay(index)
   get_layer(self, index)
   table.remove(self.draft.overlaypacks, index)
end

function Session:set_overlay(index, name)
   local layer = get_layer(self, index)
   assert(self.registry.overlaypacks[name], "неизвестный набор оверлеев")
   if layer.name == name then
      return
   end
   for other_index, other in ipairs(self.draft.overlaypacks) do
      assert(other_index == index or other.name ~= name, "набор уже используется")
   end
   layer.name = name
end

function Session:set_position(index, name)
   local layer = get_layer(self, index)
   if name == "custom" then
      return
   end
   local point = assert(positions[name], "неизвестное положение")
   layer.x, layer.y = point[1], point[2]
end

function Session:set_transform(index, scale, x, y)
   local layer = get_layer(self, index)
   validate_coordinate(scale, 3, false)
   validate_coordinate(x, nil, true)
   validate_coordinate(y, nil, true)
   layer.scale, layer.x, layer.y = scale, x, y
end

function Session:apply()
   self.accepted = copy(self.draft)
   return self:get_draft()
end

function Session:cancel()
   return self:open()
end

function Session:reset()
   self.draft = copy(self.defaults)
   return self:get_draft()
end

return state
