-- Исполняется через штатный cl_lua в уже запущенной клиентской VM.
LuaUserData.RegisterType("Barotrauma.SaveUtil")
local save_util = LuaUserData.CreateStatic("Barotrauma.SaveUtil")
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
