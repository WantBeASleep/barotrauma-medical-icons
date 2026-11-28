if not CLIENT then
    return
end

local MOD_PATH = ...
local LUA_PATH = MOD_PATH .. "/Lua/limanchel/medical_icons"

local ENV = "dev"

---@type errors.Lib
local errors = assert(loadfile(LUA_PATH .. "/lib/errors/errors.lua"))()

---@type logger.module
local logger = assert(loadfile(LUA_PATH .. "/lib/logger/logger.lua"))()

local console = LuaUserData.CreateStatic("Barotrauma.DebugConsole")
local sink = {}

function sink:write(text, color)
    console.NewMessage(text, color, false)
end

local log_level = ENV == "prod" and logger.levels.warning or logger.levels.trace

---@type logger.logger
local log = logger.new({
    prefix = "QoL - Medical Items",
    min_level = log_level,
    sink = sink,
})

local menu = assert(loadfile(LUA_PATH .. "/menu/init.lua"))(MOD_PATH, LUA_PATH, log, errors)
menu.init()
