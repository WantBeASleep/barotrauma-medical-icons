---@class AtlasNaming
---@field build fun(value: settings): string

---@type AtlasNaming
local atlas_naming = {}

---@param overlaypack overlaypack_setting
---@return string
local function format_overlaypack(overlaypack)
    return string.format(
        "%s@%s,%s,%s",
        overlaypack.name,
        tostring(overlaypack.x),
        tostring(overlaypack.y),
        tostring(overlaypack.scale)
    )
end

---@param overlaypacks overlaypack_setting[]
---@return string
local function format_overlaypacks(overlaypacks)
    local parts = {}
    for _, overlaypack in ipairs(overlaypacks) do
        table.insert(parts, format_overlaypack(overlaypack))
    end

    return table.concat(parts, ";")
end

---@param value settings
---@return string
function atlas_naming.build(value)
    return string.format(
        "v%s__tp=%s__op=%s",
        tostring(value.version),
        value.texturepack,
        format_overlaypacks(value.overlaypacks)
    )
end

return atlas_naming
