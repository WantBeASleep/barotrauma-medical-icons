local busted = require("busted")
local assert = require("luassert")

busted.describe("Каталог готовых атласов", function()
   busted.it(
      "загружает наборы из индексов, сохраняя привязки и пути",
      function()
         local loaded, catalog = pcall(require, "limanchel.medical_icons.ui.catalog.catalog")
         assert.is_true(loaded, tostring(catalog))
         local fixture = {
            ["/mod/assets/texturepacks/index.json"] = { "default" },
            ["/mod/assets/overlaypacks/index.json"] = { "effects", "labels" },
            ["/mod/assets/texturepacks/default/item_atlas.json"] = {
               { item = "medicine", icon_x = 0, icon_y = 0, icon_width = 64, icon_height = 64 },
            },
            ["/mod/assets/overlaypacks/effects/overlay_atlas.json"] = {
               { overlay = "heal", x = 0, y = 0, width = 24, height = 24 },
            },
            ["/mod/assets/overlaypacks/labels/overlay_atlas.json"] = {},
            ["/mod/assets/overlaypacks/effects/item_overlays/default.json"] = {
               { item = "medicine", overlay = "heal" },
            },
         }
         local registry = catalog
            .new({
               mod_path = "/mod",
               read_text = function(path)
                  return fixture[path] and path or nil
               end,
               decode_json = function(path)
                  return fixture[path]
               end,
            })
            :load()
         assert.are.same({ "effects", "labels" }, registry.overlaypack_names)
         assert.are.equal("/mod/assets/texturepacks/default/icons.png", registry.texturepacks.default.icons_path)
         assert.are.equal("heal", registry.overlaypacks.effects.item_overlays.default[1].overlay)
         assert.are.same({}, registry.overlaypacks.labels.item_overlays.default)
      end
   )

   busted.it(
      "отсутствующий обязательный индекс не заменяет пустым каталогом",
      function()
         local loaded, catalog = pcall(require, "limanchel.medical_icons.ui.catalog.catalog")
         assert.is_true(loaded, tostring(catalog))
         assert.has_error(function()
            catalog
               .new({
                  mod_path = "/mod",
                  read_text = function()
                     return nil
                  end,
                  decode_json = function()
                     return {}
                  end,
               })
               :load()
         end)
      end
   )
end)
