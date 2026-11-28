local busted = require("busted")
local assert = require("luassert")

local settings = require("limanchel.medical_icons.domain.settings.settings")
local goerrors = require("limanchel.pkg.goerrors.v0_1_0.goerrors")

local function registry()
   return {
      texturepack_names = { "vanilla", "default" },
      overlaypack_names = { "labels", "status_icons" },
      texturepacks = { vanilla = {}, default = {} },
      overlaypacks = { labels = {}, status_icons = {} },
   }
end

local function value()
   return {
      version = 3,
      texturepack = "vanilla",
      overlaypacks = {
         { name = "labels", x = -129, y = 256, scale = 0 },
         { name = "status_icons", x = 100, y = -300, scale = 3 },
         { name = "labels", x = 0, y = 0, scale = 1.5 },
      },
   }
end

local function fixture(options)
   options = options or {}
   local missing = goerrors.new("missing")
   local memory = { text = options.text, writes = 0, legacy_reads = 0 }
   local store = { errors = { not_found = missing } }
   function store.load(key)
      assert.are.equal("medical-icons/settings.json", key)
      if options.read_error then
         return nil, options.read_error
      end
      if memory.text == nil then
         return nil, goerrors.wrap("load", missing)
      end
      return memory.text
   end
   function store.save(key, text)
      assert.are.equal("medical-icons/settings.json", key)
      memory.writes = memory.writes + 1
      if options.write_error then
         return nil, options.write_error
      end
      memory.text = text
      return true
   end
   local function decode_json(text)
      if options.decode_json then
         return options.decode_json(text)
      end
      assert.are.equal("saved", text)
      return options.decoded or value()
   end
   local function encode_json(document)
      if options.encode_json then
         return options.encode_json(document)
      end
      memory.encoded = document
      return "encoded"
   end
   local read_legacy
   if options.legacy ~= nil or options.legacy_error then
      function read_legacy()
         memory.legacy_reads = memory.legacy_reads + 1
         return options.legacy, options.legacy_error
      end
   end
   return settings.new({
      registry = options.registry or registry(),
      store = store,
      decode_json = decode_json,
      encode_json = encode_json,
      read_legacy = read_legacy,
   }),
      memory
end

local function assert_warning(warning)
   assert.is_table(warning)
   assert.is_function(warning.error)
   assert.is_string(warning:error())
end

busted.describe("Настройки v3", function()
   busted.it(
      "создаёт независимые defaults с предпочтительными паками",
      function()
         local subject = fixture()
         local first = subject:defaults()
         assert.are.same({
            version = 3,
            texturepack = "default",
            overlaypacks = {
               { name = "status_icons", x = 0, y = 0, scale = 1 },
            },
         }, first)
         first.overlaypacks[1].x = 999
         assert.are.equal(0, subject:defaults().overlaypacks[1].x)
      end
   )

   busted.it(
      "выбирает первые доступные паки при отсутствии предпочтительных",
      function()
         local subject = fixture({
            registry = {
               texturepack_names = { "vanilla" },
               overlaypack_names = { "labels" },
               texturepacks = { vanilla = {} },
               overlaypacks = { labels = {} },
            },
         })
         local defaults = subject:defaults()
         assert.are.equal("vanilla", defaults.texturepack)
         assert.are.same({ { name = "labels", x = 0, y = 0, scale = 1 } }, defaults.overlaypacks)
      end
   )

   busted.it(
      "переживает пустой каталог и не сохраняет непригодные defaults",
      function()
         local subject, memory = fixture({
            registry = {
               texturepack_names = {},
               overlaypack_names = {},
               texturepacks = {},
               overlaypacks = {},
            },
         })
         local loaded = subject:load()
         assert.is_nil(loaded.texturepack)
         assert.are.same({}, loaded.overlaypacks)
         local ok, err = subject:save(loaded)
         assert.is_nil(ok)
         assert_warning(err)
         assert.are.equal(0, memory.writes)
      end
   )

   busted.it(
      "сохраняет порядок, дубли и неограниченные целые смещения",
      function()
         assert.is_true(settings.validate(registry(), value()))
         local subject = fixture({ text = "saved" })
         local loaded, warning = subject:load()
         assert.are.same(value(), loaded)
         assert.is_nil(warning)
      end
   )

   busted.it(
      "копирует вложенные слои без общего изменяемого состояния",
      function()
         local original = value()
         local copied = settings.copy(original)
         copied.overlaypacks[1].x = 5
         table.remove(copied.overlaypacks, 2)
         assert.are.equal(-129, original.overlaypacks[1].x)
         assert.are.equal(3, #original.overlaypacks)
      end
   )

   busted.it(
      "не отдаёт таблицу декодера как собственное состояние",
      function()
         local decoded = value()
         local subject = fixture({ text = "saved", decoded = decoded })
         local loaded = subject:load()
         loaded.overlaypacks[1].x = 1
         assert.are.equal(-129, decoded.overlaypacks[1].x)
      end
   )

   local invalid = {
      {
         name = "неизвестная версия",
         change = function(document)
            document.version = 4
         end,
      },
      {
         name = "отсутствие версии",
         change = function(document)
            document.version = nil
         end,
      },
      {
         name = "отсутствующий текстурпак",
         change = function(document)
            document.texturepack = "gone"
         end,
      },
      {
         name = "отсутствующий оверлей",
         change = function(document)
            document.overlaypacks[1].name = "gone"
         end,
      },
      {
         name = "пропуск индекса",
         change = function(document)
            document.overlaypacks[2] = nil
         end,
      },
      {
         name = "нулевой индекс",
         change = function(document)
            document.overlaypacks[0] = {}
         end,
      },
      {
         name = "строковый индекс",
         change = function(document)
            document.overlaypacks.extra = {}
         end,
      },
      {
         name = "дробная координата",
         change = function(document)
            document.overlaypacks[1].x = 0.5
         end,
      },
      {
         name = "бесконечная координата",
         change = function(document)
            document.overlaypacks[1].y = math.huge
         end,
      },
      {
         name = "NaN координата",
         change = function(document)
            document.overlaypacks[1].x = math.huge - math.huge
         end,
      },
      {
         name = "бесконечный масштаб",
         change = function(document)
            document.overlaypacks[1].scale = math.huge
         end,
      },
      {
         name = "NaN масштаб",
         change = function(document)
            document.overlaypacks[1].scale = math.huge - math.huge
         end,
      },
      {
         name = "отрицательный масштаб",
         change = function(document)
            document.overlaypacks[1].scale = -0.1
         end,
      },
      {
         name = "слишком большой масштаб",
         change = function(document)
            document.overlaypacks[1].scale = 3.1
         end,
      },
      {
         name = "неверный тип слоя",
         change = function(document)
            document.overlaypacks[1] = false
         end,
      },
      {
         name = "неверный тип коллекции",
         change = function(document)
            document.overlaypacks = "bad"
         end,
      },
   }
   for _, case in ipairs(invalid) do
      busted.it("диагностирует: " .. case.name, function()
         local document = value()
         case.change(document)
         local ok, err = settings.validate(registry(), document)
         assert.is_nil(ok)
         assert_warning(err)
         local subject, memory = fixture({ text = "saved", decoded = document })
         local loaded, warning = subject:load()
         assert.are.same(subject:defaults(), loaded)
         assert_warning(warning)
         assert.are.equal("saved", memory.text)
         assert.are.equal(0, memory.writes)
      end)
   end

   busted.it("диагностирует JSON scalar", function()
      local ok, err = settings.validate(registry(), false)
      assert.is_nil(ok)
      assert_warning(err)
   end)

   busted.it("возвращает defaults при отсутствии файлов без записи", function()
      local subject, memory = fixture()
      local loaded, warning = subject:load()
      assert.are.same(subject:defaults(), loaded)
      assert.is_nil(warning)
      assert.are.equal(0, memory.writes)
   end)

   busted.it("читает legacy только при not_found и ничего не записывает", function()
      local subject, memory = fixture({ legacy = "saved" })
      local loaded, warning = subject:load()
      assert.are.same(value(), loaded)
      assert_warning(warning)
      assert.are.equal(1, memory.legacy_reads)
      assert.are.equal(0, memory.writes)
      assert.is_nil(memory.text)
   end)

   busted.it("предпочитает новый файл legacy", function()
      local subject, memory = fixture({ text = "saved", legacy = "invalid" })
      local loaded, warning = subject:load()
      assert.are.same(value(), loaded)
      assert.is_nil(warning)
      assert.are.equal(0, memory.legacy_reads)
   end)

   busted.it("не подменяет нечитаемый новый файл legacy", function()
      local cause = goerrors.new("disk")
      local subject, memory = fixture({ read_error = cause, legacy = "saved" })
      local loaded, warning = subject:load()
      assert.are.same(subject:defaults(), loaded)
      assert.is_true(goerrors.is(warning, cause))
      assert.are.equal(0, memory.legacy_reads)
      assert.are.equal(0, memory.writes)
   end)

   busted.it("возвращает defaults и причину при ошибке legacy", function()
      local cause = goerrors.new("legacy disk")
      local subject, memory = fixture({ legacy_error = cause })
      local loaded, warning = subject:load()
      assert.are.same(subject:defaults(), loaded)
      assert.is_true(goerrors.is(warning, cause))
      assert.are.equal(0, memory.writes)
   end)

   busted.it("возвращает defaults при исключении JSON без перезаписи", function()
      local subject, memory = fixture({
         text = "corrupted",
         legacy = "saved",
         decode_json = function()
            error("JSON")
         end,
      })
      local loaded, warning = subject:load()
      assert.are.same(subject:defaults(), loaded)
      assert_warning(warning)
      assert.are.equal("corrupted", memory.text)
      assert.are.equal(0, memory.legacy_reads)
      assert.are.equal(0, memory.writes)
   end)

   busted.it(
      "не считает ожидаемую ошибку декодера корректным JSON",
      function()
         local cause = goerrors.new("decode")
         local subject = fixture({
            text = "bad",
            decode_json = function()
               return nil, cause
            end,
         })
         local loaded, warning = subject:load()
         assert.are.same(subject:defaults(), loaded)
         assert.is_true(goerrors.is(warning, cause))
      end
   )

   busted.it(
      "сохраняет проверенную копию через точечный API filestore",
      function()
         local subject, memory = fixture()
         local original = value()
         assert.is_true(subject:save(original))
         assert.are.equal("encoded", memory.text)
         assert.are.same(original, memory.encoded)
         memory.encoded.overlaypacks[1].x = 7
         assert.are.equal(-129, original.overlaypacks[1].x)
         assert.are.equal(1, memory.writes)
      end
   )

   busted.it("не пишет невалидные настройки", function()
      local subject, memory = fixture()
      local document = value()
      document.version = 99
      local ok, err = subject:save(document)
      assert.is_nil(ok)
      assert_warning(err)
      assert.are.equal(0, memory.writes)
   end)

   busted.it("не считает сбой записи успехом", function()
      local cause = goerrors.new("write")
      local subject = fixture({ write_error = cause })
      local ok, err = subject:save(value())
      assert.is_nil(ok)
      assert.is_true(goerrors.is(err, cause))
   end)

   busted.it("возвращает ошибку сериализации без записи", function()
      local subject, memory = fixture({
         encode_json = function()
            error("encode")
         end,
      })
      local ok, err = subject:save(value())
      assert.is_nil(ok)
      assert_warning(err)
      assert.are.equal(0, memory.writes)
   end)

   busted.it("сохраняет причину ожидаемой ошибки сериализации", function()
      local cause = goerrors.new("encode")
      local subject, memory = fixture({
         encode_json = function()
            return nil, cause
         end,
      })
      local ok, err = subject:save(value())
      assert.is_nil(ok)
      assert.is_true(goerrors.is(err, cause))
      assert.are.equal(0, memory.writes)
   end)

   busted.it("диагностирует неверный результат кодера до записи", function()
      local subject, memory = fixture({
         encode_json = function()
            return false
         end,
      })
      local ok, err = subject:save(value())
      assert.is_nil(ok)
      assert_warning(err)
      assert.are.equal(0, memory.writes)
   end)
end)

busted.describe("Неизвестные поля v3", function()
   for _, scope in ipairs({ "root", "layer" }) do
      busted.it(
         "отвергает лишние поля " .. scope .. " до копирования без записи",
         function()
            local document = value()
            local target = scope == "root" and document or document.overlaypacks[1]
            target.future_field = { preserved = true }
            local valid, validation_error = settings.validate(registry(), document)
            assert.is_nil(valid)
            assert_warning(validation_error)
            local subject, memory = fixture({ text = "saved", decoded = document })
            local loaded, warning = subject:load()
            assert.are.same(subject:defaults(), loaded)
            assert_warning(warning)
            assert.are.equal("saved", memory.text)
            assert.are.equal(0, memory.writes)
            assert.are.same({ preserved = true }, target.future_field)
         end
      )
   end
end)
