---@alias OverlayCalculatorOperation
---| '"init"'
---| '"calculate"'

---@class OverlayCalculator
---@field init fun(options: OverlayCalculatorOptions|nil)
---@field calculate fun(request: OverlayCalculatorRequest): OverlayCalculatorResult|nil, OverlayCalculatorError|nil

local _, lua_path, log = ...

local module_path = lua_path .. "/csharp/overlay_calculator"
local error_factory = assert(loadfile(module_path .. "/error_factory.lua"))()
local tracing = assert(loadfile(module_path .. "/tracing.lua"))(log)
local csharp_bridge = assert(loadfile(module_path .. "/csharp_bridge.lua"))(error_factory)

---@type OverlayCalculator
local overlay_calculator = {}

local OPERATION = {
    init = "init",
    calculate = "calculate",
}

---@class OverlayCalculatorDescriptors
---@field csharp_calculator OverlayCalculatorUserData|nil
---@field csharp_coords any|nil
---@field csharp_request_dto any|nil

---@type OverlayCalculatorDescriptors
local descriptors = {
    csharp_calculator = nil,
    csharp_coords = nil,
    csharp_request_dto = nil,
}

---Resets cached C# handles before C# registration.
---@return nil
local function reset_descriptors()
    descriptors.csharp_calculator = nil
    descriptors.csharp_coords = nil
    descriptors.csharp_request_dto = nil
end

---Initializes all C# helpers needed by the overlay calculator.
---@param options OverlayCalculatorOptions|nil
---@return nil
function overlay_calculator.init(options)
    tracing.call(OPERATION.init, nil)
    reset_descriptors()

    local csharp_types, init_err = csharp_bridge.init(options)
    if csharp_types == nil then
        tracing.failure(init_err)
        error(string.format("overlay calculator C# init failed: code=%s; message=%s", init_err.code, init_err.message))
    end

    descriptors.csharp_calculator = csharp_types.calculator
    descriptors.csharp_coords = csharp_types.coords
    descriptors.csharp_request_dto = csharp_types.request
    tracing.success(OPERATION.init, nil)
end

---Builds the C# request DTO expected by OverlayCalculator.Calculate.
---@param request OverlayCalculatorRequest
---@return any|nil csharp_request
---@return OverlayCalculatorError|nil err
local function create_csharp_request(request)
    local ok, result = pcall(function()
        local container_size = descriptors.csharp_coords.init(request.ContainerSize.X, request.ContainerSize.Y)
        local content_size = descriptors.csharp_coords.init(request.ContentSize.X, request.ContentSize.Y)
        local desired_position = descriptors.csharp_coords.init(request.DesiredPosition.X, request.DesiredPosition.Y)

        return descriptors.csharp_request_dto.init(container_size, content_size, desired_position)
    end)

    if not ok then
        return nil, error_factory.new(OPERATION.calculate, result)
    end

    return result, nil
end

---Calls the C# overlay calculator. Geometry validation and placement logic live in C#.
---@param request OverlayCalculatorRequest
---@return OverlayCalculatorResult|nil result
---@return OverlayCalculatorError|nil err
function overlay_calculator.calculate(request)
    tracing.call(OPERATION.calculate, nil)

    local csharp_request = nil
    if request ~= nil then
        local request_err = nil
        csharp_request, request_err = create_csharp_request(request)
        if csharp_request == nil then
            tracing.failure(request_err)
            return nil, request_err
        end
    end

    local ok, result = pcall(function()
        return descriptors.csharp_calculator.Calculate(csharp_request)
    end)

    if not ok then
        local err = error_factory.new(OPERATION.calculate, result)
        tracing.failure(err)
        return nil, err
    end

    tracing.success(OPERATION.calculate, nil)
    ---@cast result OverlayCalculatorResult
    return result, nil
end

return overlay_calculator
