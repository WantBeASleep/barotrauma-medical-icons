---@meta limanchel.medical_icons.composition.item_plan.item_plan
---@class medical_icons.composition.IconSource
---@field atlas_path string
---@field x integer
---@field y integer
---@field width integer
---@field height integer
---@class medical_icons.composition.OverlayOperation: medical_icons.composition.IconSource
---@field offset_x number
---@field offset_y number
---@field scale number
---@field target_width integer
---@field target_height integer
---@class medical_icons.composition.IconPlan
---@field base medical_icons.composition.IconSource
---@field overlays medical_icons.composition.OverlayOperation[]
---@class medical_icons.composition.ItemPlanModule
---@field build fun(registry: medical_icons.Registry, settings: medical_icons.domain.Settings, item_name: string?): medical_icons.composition.IconPlan? nil для отсутствующего предмета.
local item_plan = {}
return item_plan
