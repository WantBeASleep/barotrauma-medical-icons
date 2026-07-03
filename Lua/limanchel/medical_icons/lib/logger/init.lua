---@alias LoggerLevel integer

local LIB_PATH = ...

---@class LoggerLevels
---@field trace LoggerLevel
---@field debug LoggerLevel
---@field info LoggerLevel
---@field warning LoggerLevel
---@field error LoggerLevel

---@type LoggerLevels
local level = {
    trace = 0,
    debug = 5,
    info = 10,
    warning = 15,
    error = 20,
}

---@type table<LoggerLevel, string>
local level_label = {
    [level.trace] = "TRACE",
    [level.debug] = "DEBUG",
    [level.info] = "INFO",
    [level.warning] = "WARN",
    [level.error] = "ERROR",
}

---@class Logger
---@field private prefix string[]
---@field private level LoggerLevel
---@field private console Barotrauma.DebugConsole|nil
---@field levels LoggerLevels
---@field init fun(self: Logger, prefix: string, min_level: LoggerLevel): nil
---@field log fun(self: Logger, message: string, message_level: LoggerLevel, color: Microsoft.Xna.Framework.Color): nil
---@field trace fun(self: Logger, message: string): nil
---@field debug fun(self: Logger, message: string): nil
---@field info fun(self: Logger, message: string): nil
---@field warn fun(self: Logger, message: string): nil
---@field error fun(self: Logger, message: string): nil
---@field withPrefix fun(self: Logger, prefix: string): Logger
local logger = {
    prefix = { "Logger" },
    level = level.info,
    console = nil,
    levels = level,
}

---Formats every logger prefix segment as a console label.
---@param prefix string[]
---@return string
local function format_prefix(prefix)
    local parts = {}

    for _, value in ipairs(prefix) do
        table.insert(parts, string.format("[%s]", value))
    end

    return table.concat(parts)
end

---Initializes the logger prefix, minimum visible level, and DebugConsole handle.
---@param prefix string
---@param min_level LoggerLevel
---@return nil
function logger:init(prefix, min_level)
    self.prefix = { prefix }
    self.level = min_level

    local ok, console = pcall(function()
        return LuaUserData.CreateStatic("Barotrauma.DebugConsole")
    end)

    if ok and console ~= nil then
        ---@diagnostic disable-next-line: assign-type-mismatch
        self.console = console
    else
        self.console = nil
        self:warn("DebugConsole initialization failed: " .. tostring(console))
    end
end

---@param message string
---@param message_level LoggerLevel
---@param color Microsoft.Xna.Framework.Color
---@private
---@return nil
function logger:log(message, message_level, color)
    local prefix_label = format_prefix(self.prefix)
    local text = string.format("[%s]%s %s", level_label[message_level], prefix_label, message)

    if self.console ~= nil then
        local ok, err = pcall(function()
            ---@diagnostic disable-next-line: invisible
            self.console.NewMessage(text, color, false)
        end)

        if ok then
            return
        end

        print(
            string.format(
                "%s[%s] DebugConsole.NewMessage failed: %s; using print fallback",
                prefix_label,
                level_label[level.error],
                tostring(err)
            )
        )
    end

    print(text)
end

---Loads one logger level method from this library folder.
---@param name string
---@return fun(self: Logger, message: string): nil
local function load_method(name)
    return assert(loadfile(string.format("%s/%s.lua", LIB_PATH, name)))(level)
end

logger.trace = load_method("trace")
logger.debug = load_method("debug")
logger.info = load_method("info")
logger.warn = load_method("warn")
logger.error = load_method("error")
logger.withPrefix = assert(loadfile(string.format("%s/with_prefix.lua", LIB_PATH)))()

---@return Logger logger
return logger
