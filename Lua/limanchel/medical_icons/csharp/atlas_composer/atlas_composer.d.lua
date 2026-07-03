---@meta

---@alias AtlasComposerErrorCode
---| '"compose_failed"'
---| '"null_operations"'
---| '"null_operation"'
---| '"null_overlays"'
---| '"invalid_overlay_scale"'
---| '"texture_read_failed"'
---| '"texture_load_failed"'
---| '"atlas_write_failed"'
---| '"graphics_device_unavailable"'
---| '"null_overlay"'
---| '"invalid_overlay_rect"'
---| '"overlay_source_out_of_bounds"'
---| '"overlay_out_of_bounds"'
---| '"empty_input_path"'
---| '"input_path_must_be_absolute"'
---| '"invalid_input_path"'
---| '"input_file_not_found"'

---@alias AtlasComposerStorageErrorCode
---| '"null_texture"'
---| '"write_png_failed"'
---| '"empty_path"'
---| '"absolute_path_not_allowed"'
---| '"invalid_path"'
---| '"storage_root_invalid"'
---| '"save_folder_unavailable"'

---@alias AtlasComposerException { Code: AtlasComposerErrorCode, Message: string }
---@alias AtlasComposerStorageException { Code: AtlasComposerStorageErrorCode, Message: string }

---@class AtlasOverlayApply
---@field OverlayAtlasSourceX integer
---@field OverlayAtlasSourceY integer
---@field OverlayAtlasSourceWidth integer
---@field OverlayAtlasSourceHeight integer
---@field OutputAtlasIconX integer
---@field OutputAtlasIconY integer

---@class AtlasComposerOverlayApplySpec
---@field OverlayAtlasSourceX integer
---@field OverlayAtlasSourceY integer
---@field OverlayAtlasSourceWidth integer
---@field OverlayAtlasSourceHeight integer
---@field OutputAtlasIconX integer
---@field OutputAtlasIconY integer

---@class AtlasOverlayApplyUserData
local AtlasOverlayApply = {}

---Creates a C# atlas overlay application DTO from primitive Lua values.
---@param overlay_atlas_source_x integer
---@param overlay_atlas_source_y integer
---@param overlay_atlas_source_width integer
---@param overlay_atlas_source_height integer
---@param output_atlas_icon_x integer
---@param output_atlas_icon_y integer
---@return AtlasOverlayApply
function AtlasOverlayApply.init(
    overlay_atlas_source_x,
    overlay_atlas_source_y,
    overlay_atlas_source_width,
    overlay_atlas_source_height,
    output_atlas_icon_x,
    output_atlas_icon_y
)
end

---@class AtlasOverlayPackOperation
---@field OverlayPackAtlasPath string
---@field OverlayOffsetWithinIconX integer
---@field OverlayOffsetWithinIconY integer
---@field OverlayScale number
---@field Overlays AtlasOverlayApply[]

---@class AtlasComposerOverlayPackOperationSpec
---@field OverlayPackAtlasPath string
---@field OverlayOffsetWithinIconX integer
---@field OverlayOffsetWithinIconY integer
---@field OverlayScale number
---@field Overlays AtlasComposerOverlayApplySpec[]

---@class AtlasOverlayPackOperationUserData
local AtlasOverlayPackOperation = {}

---Creates a C# atlas overlaypack operation DTO from overlay DTO values.
---@param overlay_pack_atlas_path string
---@param overlay_offset_within_icon_x integer
---@param overlay_offset_within_icon_y integer
---@param overlay_scale number
---@param overlays AtlasOverlayApply[]
---@return AtlasOverlayPackOperation
function AtlasOverlayPackOperation.init(
    overlay_pack_atlas_path,
    overlay_offset_within_icon_x,
    overlay_offset_within_icon_y,
    overlay_scale,
    overlays
)
end

---@class AtlasComposerUserData
local AtlasComposer = {}

---Composes overlay rectangles into an input atlas and writes the output through Storage.
---@param input_atlas_path string
---@param output_storage_path string
---@param operations AtlasOverlayPackOperation[]
---@return integer
---@throws AtlasComposerException
---@throws AtlasComposerStorageException
function AtlasComposer.Compose(input_atlas_path, output_storage_path, operations) end

---@class AtlasComposer
local AtlasComposerLib = {}

---Initializes C# helpers used by the Lua atlas composer library.
function AtlasComposerLib.init() end

---Composes overlay rectangles into an input atlas and writes the output through Storage.
---@param input_atlas_path string
---@param output_storage_path string
---@param operations AtlasComposerOverlayPackOperationSpec[]
---@return string|nil output_storage_path
---@return AtlasComposerError|nil err
function AtlasComposerLib.compose(input_atlas_path, output_storage_path, operations) end
