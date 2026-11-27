local busted = require("busted")
local assert = require("luassert")

busted.describe("Отрисовка иконок", function()
   busted.it(
      "масштабирует слои от одного начала и освобождает собственный атлас один раз",
      function()
         local loaded, renderer = pcall(require, "limanchel.medical_icons.ui.renderer.renderer")
         assert.is_true(loaded, tostring(renderer))
         local draws, removed = {}, 0
         local api = {
            vector = function(x, y)
               return { X = x, Y = y }
            end,
            rectangle = function(x, y, width, height)
               return { X = x, Y = y, Width = width, Height = height }
            end,
            white = "white",
            zero = { X = 0, Y = 0 },
            sprite = function()
               local sprite = {}
               sprite.Draw = function(_, position, color, _, rotation, scale)
                  draws[#draws + 1] = {
                     source = sprite.SourceRect,
                     position = position,
                     color = color,
                     rotation = rotation,
                     scale = scale,
                  }
               end
               sprite.Remove = function()
                  removed = removed + 1
               end
               return sprite
            end,
         }
         local painter =
            renderer.new({ texturepacks = { test = { icons_path = "atlas.png" } }, overlaypacks = {} }, api)
         local data = {
            base = { atlas_path = "atlas.png", x = 64, y = 0, width = 64, height = 64 },
            overlays = {
               {
                  atlas_path = "atlas.png",
                  x = 0,
                  y = 64,
                  width = 24,
                  height = 24,
                  offset_x = 28,
                  offset_y = 28,
                  scale = 1.5,
               },
               {
                  atlas_path = "atlas.png",
                  x = 0,
                  y = 64,
                  width = 24,
                  height = 24,
                  offset_x = 0,
                  offset_y = 0,
                  scale = 0,
               },
            },
         }
         painter:draw({}, { Rect = { X = 10, Y = 20, Width = 256, Height = 256 } }, data, 3)
         assert.are.equal(2, #draws)
         assert.are.same({ X = 42, Y = 52 }, draws[1].position)
         assert.are.same({ X = 126, Y = 136 }, draws[2].position)
         assert.are.equal(4.5, draws[2].scale)
         painter:dispose()
         painter:dispose()
         assert.are.equal(1, removed)
      end
   )
end)
