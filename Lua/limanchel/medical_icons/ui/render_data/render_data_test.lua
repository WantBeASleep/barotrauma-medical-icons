local busted = require("busted")
local assert = require("luassert")

local function build(settings, name)
   local loaded, render_data = pcall(require, "limanchel.medical_icons.ui.render_data.render_data")
   assert.is_true(loaded, tostring(render_data))
   local registry = {
      texturepacks = {
         base = {
            icons_path = "base.png",
            item_atlas = {
               { item = "medicine", icon_x = 64, icon_y = 128, icon_width = 64, icon_height = 64 },
            },
         },
      },
      overlaypacks = {
         effects = {
            atlas_path = "effects.png",
            item_overlays = { base = {
               { item = "medicine", overlay = "heal" },
            } },
            overlay_atlas = { { overlay = "heal", x = 24, y = 0, width = 24, height = 24 } },
         },
         labels = { atlas_path = "labels.png", item_overlays = { base = {} }, overlay_atlas = {} },
      },
   }
   return render_data.build(registry, settings, name)
end

busted.describe("План предпросмотра", function()
   busted.it(
      "привязывает реальные метки и прижимает их к краю с учётом масштаба",
      function()
         local data = build({
            texturepack = "base",
            overlaypacks = {
               { name = "labels", x = 0, y = 0, scale = 1 },
               { name = "effects", x = 64, y = 64, scale = 1.5 },
            },
         }, "medicine")
         assert.are.same({ atlas_path = "base.png", x = 64, y = 128, width = 64, height = 64 }, data.base)
         assert.are.same({
            {
               atlas_path = "effects.png",
               x = 24,
               y = 0,
               width = 24,
               height = 24,
               offset_x = 28,
               offset_y = 28,
               scale = 1.5,
               target_width = 36,
               target_height = 36,
            },
         }, data.overlays)
      end
   )

   busted.it("сохраняет порядок наложений", function()
      local data = build({
         texturepack = "base",
         overlaypacks = {
            { name = "effects", x = 3, y = 7, scale = 1 },
            { name = "effects", x = 12, y = 14, scale = 2 },
         },
      }, "medicine")
      assert.are.equal(3, data.overlays[1].offset_x)
      assert.are.equal(12, data.overlays[2].offset_x)
   end)

   busted.it(
      "пустой или отсутствующий предмет не превращает в чужую иконку",
      function()
         assert.is_nil(build({ texturepack = "base", overlaypacks = {} }, nil))
         assert.is_nil(build({ texturepack = "base", overlaypacks = {} }, "absent"))
      end
   )
end)
