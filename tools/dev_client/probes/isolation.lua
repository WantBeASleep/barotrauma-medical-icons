-- Исполняется через штатный cl_lua в уже запущенной клиентской VM.
assert(
   LuaUserData.IsRegistered("MedicalIcons.V21.Platform.ClientPlatform"),
   "C# bridge не экспортировал ClientPlatform"
)
local save_util = LuaUserData.CreateStatic("MedicalIcons.V21.Platform.ClientPlatform")
assert(string.find(Game.SaveFolder, "medical-icons-dev21", 1, true), "Game.SaveFolder не изолирован")
assert(
   string.find(save_util.DefaultSaveFolder, "medical-icons-dev21", 1, true),
   "SaveUtil.DefaultSaveFolder не изолирован"
)
print(
   "MEDICAL_ICONS_DEV_ISOLATION SaveFolder=" .. Game.SaveFolder .. " DefaultSaveFolder=" .. save_util.DefaultSaveFolder
)
File.CreateDirectory(Game.SaveFolder .. "/ModFiles")
File.Write(
   Game.SaveFolder .. "/ModFiles/dev-isolation.txt",
   "SaveFolder=" .. Game.SaveFolder .. "\nDefaultSaveFolder=" .. save_util.DefaultSaveFolder
)
