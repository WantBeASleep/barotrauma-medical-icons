local geometry = {}

local function clamp(value, minimum, maximum)
   return math.max(minimum, math.min(maximum, value))
end

function geometry.place(width, height, source_width, source_height, x, y, scale)
   if scale == 0 then
      return nil
   end
   local target_width = math.max(1, math.floor(source_width * scale + 0.5))
   local target_height = math.max(1, math.floor(source_height * scale + 0.5))
   return {
      x = clamp(x, math.min(0, width - target_width), math.max(0, width - target_width)),
      y = clamp(y, math.min(0, height - target_height), math.max(0, height - target_height)),
      width = target_width,
      height = target_height,
   }
end

return geometry
