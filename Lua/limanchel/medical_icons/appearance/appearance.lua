local appearance = {}
local handles = { ampoule = { -3, -7 }, pocket_injector = { -2, -8 }, vial = { -2, -9 } }

function appearance.get(texturepack, metadata)
   local handle = texturepack == "default" and handles[metadata.texture]
   if not handle then
      return
   end
   return { hold_angle = 7, handle1 = { x = handle[1], y = handle[2] }, handle2 = { x = handle[1], y = handle[2] } }
end

return appearance
