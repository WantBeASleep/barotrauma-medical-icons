---@meta

---@alias OverlayCalculatorErrorCode
---| '"null_request"'
---| '"invalid_container_size"'
---| '"invalid_content_size"'
---| '"invalid_desired_position"'

---@alias OverlayCalculatorException { Code: OverlayCalculatorErrorCode, Message: string }

---@class OverlayCalculatorCoords
---@field X integer
---@field Y integer

---@class OverlayCalculatorCoordsUserData
local OverlayCalculatorCoords = {}

---Creates a C# overlay calculator coordinate DTO from primitive Lua values.
---@param x integer
---@param y integer
---@return OverlayCalculatorCoords
function OverlayCalculatorCoords.init(x, y) end

---@class OverlayCalculatorRect
---@field X integer
---@field Y integer
---@field Width integer
---@field Height integer

---@class OverlayCalculatorRequest
---@field ContainerSize OverlayCalculatorCoords
---@field ContentSize OverlayCalculatorCoords
---@field DesiredPosition OverlayCalculatorCoords

---@class OverlayCalculatorRequestUserData
local OverlayCalculatorRequest = {}

---Creates a C# overlay calculator request DTO from coordinate DTO values.
---@param container_size OverlayCalculatorCoords
---@param content_size OverlayCalculatorCoords
---@param desired_position OverlayCalculatorCoords
---@return OverlayCalculatorRequest
function OverlayCalculatorRequest.init(container_size, content_size, desired_position) end

---@class OverlayCalculatorResult
---@field SourceRect OverlayCalculatorRect
---@field TargetPosition OverlayCalculatorCoords

---@class OverlayCalculatorUserData
local OverlayCalculator = {}

---Calculates which part of prepared overlay content is visible inside a container.
---@param request OverlayCalculatorRequest
---@return OverlayCalculatorResult
---@throws OverlayCalculatorException
function OverlayCalculator.Calculate(request) end

---@class OverlayCalculatorOptions
---@field type_name string|nil
---@field coords_type_name string|nil
---@field rect_type_name string|nil
---@field request_type_name string|nil
---@field result_type_name string|nil
---@field csharp_calculator OverlayCalculatorUserData|nil

---@class OverlayCalculator
local OverlayCalculatorLib = {}

---Initializes C# helpers used by the Lua overlay calculator library.
---@param options OverlayCalculatorOptions|nil
function OverlayCalculatorLib.init(options) end

---Calculates which part of prepared overlay content is visible inside a container.
---@param request OverlayCalculatorRequest
---@return OverlayCalculatorResult|nil result
---@return OverlayCalculatorError|nil err
function OverlayCalculatorLib.calculate(request) end
