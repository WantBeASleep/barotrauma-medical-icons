---@class OverrideAtlasIndex
---@field by_item table<string, item_atlas_item>
---@field items item_atlas_item[]

---@class OverrideAtlasIndexBuilder
---@field build fun(item_atlas: item_atlas_item[]): OverrideAtlasIndex

---@type OverrideAtlasIndexBuilder
local atlas_index = {}

---@param item_atlas item_atlas_item[]
---@return OverrideAtlasIndex
---Builds direct item lookup while preserving the original atlas iteration order.
function atlas_index.build(item_atlas)
    if item_atlas == nil then
        error("item_atlas is required")
    end

    local by_item = {}

    for _, item in ipairs(item_atlas) do
        by_item[item.item] = item
    end

    return {
        by_item = by_item,
        items = item_atlas,
    }
end

return atlas_index
