---@class OverlayCalculatorCSharpTypes
---@field calculator OverlayCalculatorUserData
---@field coords any
---@field request any

---@class OverlayCalculatorCSharpBridge
---@field init fun(options: OverlayCalculatorOptions|nil): OverlayCalculatorCSharpTypes|nil, OverlayCalculatorError|nil

local error_factory = ...

---@type OverlayCalculatorCSharpBridge
local csharp_bridge = {}

local DEFAULT_TYPE_NAME = "MedicalIcons.OverlayCalculator"
local DEFAULT_COORDS_TYPE_NAME = "MedicalIcons.OverlayCalculatorCoords"
local DEFAULT_RECT_TYPE_NAME = "MedicalIcons.OverlayCalculatorRect"
local DEFAULT_REQUEST_TYPE_NAME = "MedicalIcons.OverlayCalculatorRequest"
local DEFAULT_RESULT_TYPE_NAME = "MedicalIcons.OverlayCalculatorResult"

local OPERATION = {
    init = "init",
}

---Registers one LuaCs-visible C# type.
---@param type_name string
---@return boolean ok
---@return OverlayCalculatorError|nil err
local function register_type(type_name)
    local register_ok, register_result = pcall(function()
        return LuaUserData.RegisterType(type_name)
    end)

    if not register_ok or register_result == nil then
        return false, error_factory.new(OPERATION.init, register_result)
    end

    return true, nil
end

---Registers one LuaCs-visible C# type and creates its static wrapper.
---@param type_name string
---@return any|nil csharp_static
---@return OverlayCalculatorError|nil err
local function create_static(type_name)
    local register_ok, register_err = register_type(type_name)
    if not register_ok then
        return nil, register_err
    end

    local create_ok, create_result = pcall(function()
        return LuaUserData.CreateStatic(type_name)
    end)

    if not create_ok or create_result == nil then
        return nil, error_factory.new(OPERATION.init, create_result)
    end

    return create_result, nil
end

---Registers all C# types used by the overlay calculator and returns the callable wrappers.
---@param options OverlayCalculatorOptions|nil
---@return OverlayCalculatorCSharpTypes|nil csharp_types
---@return OverlayCalculatorError|nil err
function csharp_bridge.init(options)
    options = options or {}

    local calculator = options.csharp_calculator
    if calculator == nil then
        local calculator_err = nil
        calculator, calculator_err = create_static(options.type_name or DEFAULT_TYPE_NAME)
        if calculator == nil then
            return nil, calculator_err
        end
    end

    local coords, coords_err = create_static(options.coords_type_name or DEFAULT_COORDS_TYPE_NAME)
    if coords == nil then
        return nil, coords_err
    end

    local request, request_err = create_static(options.request_type_name or DEFAULT_REQUEST_TYPE_NAME)
    if request == nil then
        return nil, request_err
    end

    local rect_ok, rect_err = register_type(options.rect_type_name or DEFAULT_RECT_TYPE_NAME)
    if not rect_ok then
        return nil, rect_err
    end

    local result_ok, result_err = register_type(options.result_type_name or DEFAULT_RESULT_TYPE_NAME)
    if not result_ok then
        return nil, result_err
    end

    ---@cast calculator OverlayCalculatorUserData
    return {
        calculator = calculator,
        coords = coords,
        request = request,
    }, nil
end

return csharp_bridge
