local busted = require("busted")
local assert = require("luassert")

local function data()
   return {
      base = { atlas_path = "base.png", x = 10, y = 20, width = 2, height = 2 },
      overlays = {
         {
            atlas_path = "mark.png",
            x = 0,
            y = 0,
            width = 3,
            height = 2,
            scale = 2,
            offset_x = -1,
            offset_y = -1,
            target_width = 6,
            target_height = 4,
         },
      },
   }
end

local function fixture()
   local created, draws, engine_disposed = {}, {}, 0
   local engine = {}
   engine.Create = function(request, width, height)
      local live = 0
      for _, surface in ipairs(created) do
         if surface.disposed == 0 then
            live = live + 1
         end
      end
      assert.is_true(
         live < 6,
         "GPU лимит должен соблюдаться до создания ресурса"
      )
      local surface = { request = request, width = width, height = height, disposed = 0 }
      surface.Draw = function(batch, x, y)
         draws[#draws + 1] = { batch = batch, x = x, y = y, surface = surface }
      end
      surface.Dispose = function()
         surface.disposed = surface.disposed + 1
      end
      created[#created + 1] = surface
      return surface
   end
   engine.Dispose = function()
      engine_disposed = engine_disposed + 1
   end
   local painter = require("limanchel.medical_icons.ui.renderer.renderer").new({
      texturepacks = { base = { icons_path = "base.png" } },
      overlaypacks = { label = { atlas_path = "mark.png" } },
   }, {
      create_renderer = function()
         return engine
      end,
      encode_json = function(value)
         return value
      end,
   })
   return painter, created, draws, function()
      return engine_disposed
   end
end

busted.describe("Предпросмотр одной готовой текстурой", function()
   busted.it("переиспользованный слот становится последним в LRU", function()
      local painter, created = fixture()
      local component = { Rect = { X = 0, Y = 0, Width = 10, Height = 10 } }
      local first = data()
      painter:draw({}, component, first, 3)
      for _ = 2, 6 do
         painter:draw({}, component, data(), 3)
      end
      painter:draw({}, component, first, 3)
      painter:draw({}, component, data(), 3)
      assert.are.equal(7, #created)
      assert.are.equal(0, created[1].disposed)
      assert.are.equal(1, created[2].disposed)
      painter:dispose()
   end)
   busted.it(
      "передаёт общий план и рисует один раз в целочисленном размере",
      function()
         local painter, created, draws = fixture()
         local draw_data = data()
         painter:draw("batch", { Rect = { X = 10, Y = 20, Width = 13, Height = 15 } }, draw_data, 3)
         assert.are.equal(1, #created)
         assert.are.equal(1, #draws)
         assert.are.equal(6, created[1].width)
         assert.are.equal(6, created[1].height)
         assert.are.equal(14, draws[1].x)
         assert.are.equal(25, draws[1].y)
         assert.are.same({ x = 10, y = 20, width = 2, height = 2 }, created[1].request.base_source)
         assert.are.same({ x = -1, y = -1, width = 6, height = 4 }, created[1].request.operations[1].target)
         assert.are.same({ x = 0, y = 0, width = 2, height = 2 }, created[1].request.operations[1].clip)
         painter:draw("batch", { Rect = { X = 0, Y = 0, Width = 13, Height = 15 } }, draw_data, 3)
         assert.are.equal(1, #created)
         assert.are.equal(2, #draws)
         painter:dispose()
      end
   )
   busted.it(
      "не удерживает старые GUI, ограничивает LRU шестью текстурами и освобождает их",
      function()
         local painter, created, _, engine_disposed = fixture()
         for _ = 1, 9 do
            painter:draw({}, { Rect = { X = 0, Y = 0, Width = 10, Height = 10 } }, data(), 3)
         end
         assert.are.equal(9, #created)
         for index = 1, 3 do
            assert.are.equal(1, created[index].disposed)
         end
         for index = 4, 9 do
            assert.are.equal(0, created[index].disposed)
         end
         painter:dispose()
         painter:dispose()
         for _, surface in ipairs(created) do
            assert.are.equal(1, surface.disposed)
         end
         assert.are.equal(1, engine_disposed())
      end
   )
   busted.it(
      "пересобирает только при смене данных или размера и поддерживает очистку окна",
      function()
         local painter, created = fixture()
         local draw_data = data()
         local component = { Rect = { X = 0, Y = 0, Width = 10, Height = 10 } }
         painter:draw({}, component, draw_data, 3)
         painter:draw({}, component, draw_data, 2)
         assert.are.equal(2, #created)
         painter:clear_cache()
         assert.are.equal(1, created[1].disposed)
         assert.are.equal(1, created[2].disposed)
         painter:draw({}, component, draw_data, 3)
         assert.are.equal(3, #created)
         painter:dispose()
      end
   )
   busted.it(
      "отсутствующий предпросмотр и пустой компонент не создают GPU ресурс",
      function()
         local painter, created = fixture()
         painter:draw({}, { Rect = { X = 0, Y = 0, Width = 0, Height = 0 } }, data(), 3)
         painter:draw({}, {}, nil, 3)
         assert.are.equal(0, #created)
         painter:dispose()
      end
   )
end)
