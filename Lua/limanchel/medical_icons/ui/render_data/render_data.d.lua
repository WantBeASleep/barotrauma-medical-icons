---@meta limanchel.medical_icons.ui.render_data.render_data
---@class medical_icons.ui.IconSource
---@field atlas_path string
---@field x integer
---@field y integer
---@field width integer
---@field height integer
---@class medical_icons.ui.OverlayDraw: medical_icons.ui.IconSource
---@field offset_x number
---@field offset_y number
---@field scale number
---@field target_width integer
---@field target_height integer
---@class medical_icons.ui.DrawData
---@field base medical_icons.ui.IconSource
---@field overlays medical_icons.ui.OverlayDraw[]
---@class medical_icons.ui.RenderDataModule
---@field build fun(registry: medical_icons.ui.Registry, settings: medical_icons.ui.Settings, item_name: string?): medical_icons.ui.DrawData? nil для отсутствующего предмета.
local render_data = {}
return render_data
