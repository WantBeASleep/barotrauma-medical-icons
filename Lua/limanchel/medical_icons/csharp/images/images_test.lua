local busted = require("busted")
local assert = require("luassert")

busted.describe("JSON-мост обработки PNG", function()
   busted.it("передаёт JSON и путь без marshalling таблиц в DTO", function()
      local bridge = require("limanchel.medical_icons.csharp.images.images")
      local calls = {}
      local backend = bridge.new({
         encode_json = function(value)
            assert.are.equal("base", value.base_path)
            return "{\"operations\":{}}"
         end,
         api = {
            Fingerprint = function(json)
               calls.json = json
               return "hash"
            end,
            Compose = function(json, path)
               calls.compose = { json, path }
               return true
            end,
            Exists = function(path)
               return path == "hit.png"
            end,
         },
      })
      assert.are.equal("hash", backend.fingerprint({ base_path = "base", operations = {} }))
      assert.are.equal("{\"operations\":{}}", calls.json)
      assert.is_true(backend.compose({ base_path = "base" }, "out.png"))
      assert.are.same({ "{\"operations\":{}}", "out.png" }, calls.compose)
      assert.is_true(backend.exists("hit.png"))
      assert.is_false(backend.exists("missing.png"))
   end)
   busted.it("оборачивает исключения IO и JSON в goerrors", function()
      local backend = require("limanchel.medical_icons.csharp.images.images").new({
         encode_json = function()
            error("json")
         end,
         api = {
            Exists = function()
               error("disk")
            end,
         },
      })
      local value, err = backend.fingerprint({})
      assert.is_nil(value)
      assert.is_truthy(err:error():find("json", 1, true))
      value, err = backend.exists("x.png")
      assert.is_nil(value)
      assert.is_truthy(err:error():find("disk", 1, true))
   end)
end)
