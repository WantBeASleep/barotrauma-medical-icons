local _, LUA_PATH, log = ...

---@type MenuComponentUtils
local utils = assert(loadfile(LUA_PATH .. "/menu/view/components/utils.lua"))(nil, LUA_PATH, log)

local STEAM_URL = "https://steamcommunity.com/sharedfiles/filedetails/?id=3748775860"

---@class SteamCallout
---@field bind fun(ui: ui_runtime.Tree)

---@type SteamCallout
local steam_callout = {}

---@param ui ui_runtime.Tree
---@return nil
function steam_callout.bind(ui)
    ui:get("window_content.header.steam_like_card.steam_like_content.steam_like_link_row.steam_like_link")
        :as_button()
        :on_click(function()
            return utils.open_url(STEAM_URL)
        end)
end

return steam_callout
