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
               {
                  item = "medicine",
                  texture = "ampoule",
                  icon_x = 0,
                  icon_y = 0,
                  icon_width = 64,
                  icon_height = 64,
                  sprite_x = 0,
                  sprite_y = 0,
                  sprite_width = 12,
                  sprite_height = 20,
               },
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

local function invalid_catalog_fixture(change, read_image_size)
   local root = "/mod/assets/"
   local files = {
      [root .. "texturepacks/index.json"] = { "base" },
      [root .. "overlaypacks/index.json"] = { "labels" },
      [root .. "texturepacks/base/item_atlas.json"] = {
         {
            item = "medicine",
            texture = "ampoule",
            icon_x = 0,
            icon_y = 0,
            icon_width = 64,
            icon_height = 64,
            sprite_x = 0,
            sprite_y = 0,
            sprite_width = 12,
            sprite_height = 20,
         },
      },
      [root .. "overlaypacks/labels/overlay_atlas.json"] = {
         { overlay = "mark", x = 0, y = 0, width = 8, height = 9 },
      },
      [root .. "overlaypacks/labels/item_overlays/base.json"] = {
         { item = "medicine", overlay = "mark" },
      },
   }
   change(files, root)
   return require("limanchel.medical_icons.ui.catalog.catalog").new({
      mod_path = "/mod",
      read_text = function(path)
         return files[path] and path
      end,
      decode_json = function(path)
         return files[path]
      end,
      read_image_size = read_image_size,
   })
end

busted.describe("Строгий каталог", function()
   local cases = {
      sparse_index = function(files, root)
         files[root .. "texturepacks/index.json"][3] = "other"
      end,
      dictionary_index = function(files, root)
         files[root .. "texturepacks/index.json"].extra = "other"
      end,
      padded_pack = function(files, root)
         files[root .. "texturepacks/index.json"][1] = " base "
      end,
      sparse_atlas = function(files, root)
         local rows = files[root .. "texturepacks/base/item_atlas.json"]
         rows[3] = rows[1]
      end,
      missing_texture = function(files, root)
         files[root .. "texturepacks/base/item_atlas.json"][1].texture = nil
      end,
      padded_item = function(files, root)
         files[root .. "texturepacks/base/item_atlas.json"][1].item = " medicine "
      end,
      invalid_icon = function(files, root)
         files[root .. "texturepacks/base/item_atlas.json"][1].icon_width = 0
      end,
      invalid_sprite = function(files, root)
         files[root .. "texturepacks/base/item_atlas.json"][1].sprite_x = -1
      end,
      duplicate_item = function(files, root)
         local rows = files[root .. "texturepacks/base/item_atlas.json"]
         rows[2] = rows[1]
      end,
      duplicate_overlay = function(files, root)
         local rows = files[root .. "overlaypacks/labels/overlay_atlas.json"]
         rows[2] = rows[1]
      end,
      invalid_overlay = function(files, root)
         files[root .. "overlaypacks/labels/overlay_atlas.json"][1].height = 0.5
      end,
      missing_overlay = function(files, root)
         files[root .. "overlaypacks/labels/overlay_atlas.json"] = {}
      end,
      unknown_item = function(files, root)
         files[root .. "overlaypacks/labels/item_overlays/base.json"][1].item = "absent"
      end,
      padded_reference = function(files, root)
         files[root .. "overlaypacks/labels/item_overlays/base.json"][1].overlay = " mark "
      end,
      duplicate_binding = function(files, root)
         local rows = files[root .. "overlaypacks/labels/item_overlays/base.json"]
         rows[2] = rows[1]
      end,
      sparse_binding = function(files, root)
         local rows = files[root .. "overlaypacks/labels/item_overlays/base.json"]
         rows[3] = rows[1]
      end,
   }
   for name, change in pairs(cases) do
      busted.it("отвергает " .. name, function()
         assert.has_error(function()
            invalid_catalog_fixture(change):load()
         end)
      end)
   end
   busted.it("разрешает отсутствующую привязку предмета", function()
      local subject = invalid_catalog_fixture(function(files, root)
         files[root .. "overlaypacks/labels/item_overlays/base.json"] = {}
      end)
      assert.are.same({}, subject:load().overlaypacks.labels.item_overlays.base)
   end)
end)

busted.describe("Границы PNG каталога", function()
   for _, path in ipairs({ "icons.png", "sprites.png", "atlas.png" }) do
      busted.it("отвергает выход прямоугольника за " .. path, function()
         local subject = invalid_catalog_fixture(function() end, function(filename)
            if filename:sub(-#path) == path then
               return { width = 1, height = 1 }
            end
            return { width = 64, height = 64 }
         end)
         assert.has_error(function()
            subject:load()
         end)
      end)
   end
end)
