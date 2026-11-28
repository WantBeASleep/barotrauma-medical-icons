-- Прямой вызов C# через действующую MoonSharp VM и настоящий GraphicsDevice.
local mod_path = "LocalMods/medical-icons"
assert(
   LuaUserData.IsRegistered("MedicalIcons.V21.Images.ImageBackend"),
   "C# bridge не экспортировал ImageBackend"
)
local backend = LuaUserData.CreateStatic("MedicalIcons.V21.Images.ImageBackend")
local fixtures = mod_path .. "/CSharp/Client/Images/fixtures/"
local plan = json.parse(File.Read(fixtures .. "plan.json"))
plan.base_path = fixtures .. plan.base_path
for _, operation in ipairs(plan.operations) do
   operation.atlas_path = fixtures .. operation.atlas_path
end
local source = json.serialize(plan)
local signature = backend.Fingerprint(source)
assert(signature == backend.Fingerprint(source), "Fingerprint неустойчив")
local directory = Game.SaveFolder .. "/ModFiles/dev-fixtures"
File.CreateDirectory(directory)
local output = directory .. "/" .. signature .. ".png"
local created = false
if not backend.Exists(output) then
   assert(backend.Compose(source, output), "Compose отказал")
   created = true
end
assert(backend.Exists(output), "PNG не создан")
local result = { fingerprint = signature, path = output, created = created }
File.Write(directory .. "/image-backend.json", json.serialize(result))
print("MEDICAL_ICONS_DEV_IMAGE_BACKEND " .. json.serialize(result))
