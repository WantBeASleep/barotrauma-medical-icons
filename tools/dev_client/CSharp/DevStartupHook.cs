using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Text.Json;
using System.Text.Json.Nodes;
using System.Threading;
using HarmonyLib;
using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

// Только одноразовый dev-процесс: IPC выполняется на игровом потоке.
public static class StartupHook
{
    static readonly string Root = AppContext.BaseDirectory;
    static readonly string Ipc = Path.Combine(Root, "DevIpc");
    static readonly BindingFlags Flags = BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Static | BindingFlags.Instance;
    static Timer timer;
    static Type main;
    static Harmony patches;
    static bool capture;
    static bool previewFixture;
    static int frames;
    static string captureId;
    static DateTime nextPoll;
    static DateTime saveLogsAt = DateTime.MaxValue;
    static bool firstUpdate = true;

    public static void Initialize()
    {
        if (!File.Exists(Path.Combine(Root, ".medical-icons-dev-runtime.json")))
            throw new InvalidOperationException("Отсутствует маркер изолированной среды.");
        Directory.CreateDirectory(Ipc);
        Log("Startup hook активирован.");
        // Установить перехват до первого вызова игрового цикла.
        var assembly = Assembly.LoadFrom(Path.Combine(Root, "Barotrauma.dll"));
        main = assembly.GetType("Barotrauma.GameMain", true);
        patches = new Harmony("medical-icons.dev-client.ipc");
        var update = main.GetMethods(Flags).Single(m => m.Name == "Update" && m.GetParameters().Length == 1);
        var draw = main.GetMethods(Flags).Single(m => m.Name == "Draw" && m.GetParameters().Length == 1);
        patches.Patch(update, postfix: new HarmonyMethod(typeof(StartupHook), nameof(Update)));
        patches.Patch(draw, postfix: new HarmonyMethod(typeof(StartupHook), nameof(Draw)));
        timer = new Timer(Prepare, null, 200, 500);
    }

    static void Log(string value) => File.AppendAllText(Path.Combine(Root, "dev-hook.log"), DateTime.UtcNow.ToString("O") + " " + value + Environment.NewLine);

    static object Read(Type type, object instance, string name) => type.GetProperty(name, Flags)?.GetValue(instance) ?? type.GetField(name, Flags)?.GetValue(instance);

    static void Prepare(object unused)
    {
        try
        {
            var assembly = AppDomain.CurrentDomain.GetAssemblies().FirstOrDefault(a => a.GetName().Name == "Barotrauma");
            main = assembly?.GetType("Barotrauma.GameMain");
            if (main == null) return;
            object title = Read(main, null, "TitleScreen");
            if (title == null || Convert.ToSingle(Read(title.GetType(), title, "LoadState")) < 100f) return;
            main.GetField("waitForKeyHit", Flags).SetValue(null, false);
            timer.Dispose();
            Log("Loaded: ожидание клавиши пройдено, ввод ОС не использован.");
        }
        catch (Exception ex) { Log(ex.ToString()); timer.Dispose(); }
    }

    static string RuntimePath(string path)
    {
        string value = Path.GetFullPath(path);
        if (!value.StartsWith(Path.GetFullPath(Root).TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase))
            throw new InvalidOperationException("Путь выходит за изолированную среду: " + value);
        return value;
    }

    static Dictionary<string, object> Status()
    {
        var result = new Dictionary<string, object>();
        var instance = Read(main, null, "Instance");
        var screen = Read(main.Assembly.GetType("Barotrauma.Screen"), null, "Selected");
        result["screen"] = screen?.GetType().Name;
        result["loading"] = Read(main, instance, "LoadingScreenOpen");
        var save = main.Assembly.GetType("Barotrauma.SaveUtil");
        result["defaultSaveFolder"] = RuntimePath((string)Read(save, null, "DefaultSaveFolder"));
        var luaSetup = AppDomain.CurrentDomain.GetAssemblies().Select(a => a.GetType("Barotrauma.LuaCsSetup")).FirstOrDefault(t => t?.GetField("_luaCsSetup", Flags)?.GetValue(null) != null);
        // Instance — ленивый конструктор платформы; наблюдение не должно запускать его раньше штатного loader.
        var lua = luaSetup?.GetField("_luaCsSetup", Flags)?.GetValue(null);
        result["luaCsState"] = lua == null ? null : Read(luaSetup, lua, "CurrentRunState")?.ToString();
        if (lua != null)
        {
            result["csRunPolicy"] = Read(luaSetup, lua, "CsRunPolicyValue")?.ToString();
            result["isCsEnabledForSession"] = Read(luaSetup, lua, "IsCsEnabledForSession");
            result["isCsEnabled"] = Read(luaSetup, lua, "IsCsEnabled");
            result["isLuaSandboxDisabled"] = Read(luaSetup, lua, "IsLuaSandboxDisabled");
        }
        // Game.SaveFolder — экспорт LuaCs из фактически загруженной сборки, без второй ALC.
        var game = lua == null ? null : Read(luaSetup, lua, "Game");
        if (game != null && Read(game.GetType(), game, "SaveFolder") is string folder) result["saveFolder"] = RuntimePath(folder);
        var gameSettings = main.Assembly.GetType("Barotrauma.GameSettings");
        var config = Read(gameSettings, null, "CurrentConfig");
        if (config != null)
        {
            var savePath = Read(config.GetType(), config, "SavePath") as string;
            if (!string.IsNullOrEmpty(savePath)) result["configuredSaveFolder"] = RuntimePath(savePath);
        }
        result["phase"] = result["luaCsState"]?.ToString() == "Running" ? "Running" : "Loaded";
        return result;
    }

    static void Reply(string id, bool ok, object value)
    {
        string destination = Path.Combine(Ipc, id + ".response.json");
        string temporary = destination + ".tmp";
        File.WriteAllText(temporary, JsonSerializer.Serialize(new { id, ok, result = value }));
        File.Move(temporary, destination, true);
    }

    public static void Update()
    {
        if (firstUpdate) { firstUpdate = false; Log("Первый игровой Update IPC."); }
        if (DateTime.UtcNow < nextPoll) return;
        nextPoll = DateTime.UtcNow.AddMilliseconds(100);
        if (DateTime.UtcNow >= saveLogsAt)
        {
            saveLogsAt = DateTime.MaxValue;
            main.Assembly.GetType("Barotrauma.DebugConsole").GetMethod("SaveLogs", Flags, null, Type.EmptyTypes, null)?.Invoke(null, null);
        }
        foreach (string path in Directory.GetFiles(Ipc, "*.request.json").OrderBy(p => p))
        {
            string id = Path.GetFileName(path).Replace(".request.json", "");
            try
            {
                using var document = JsonDocument.Parse(File.ReadAllText(path));
                var request = document.RootElement;
                if (request.GetProperty("id").GetString() != id) throw new InvalidDataException("ID запроса не совпадает с именем файла.");
                string command = request.GetProperty("command").GetString();
                string value = request.TryGetProperty("value", out var v) ? v.GetString() : "";
                var console = main.Assembly.GetType("Barotrauma.DebugConsole");
                switch (command)
                {
                    case "status": Reply(id, true, Status()); break;
                    case "console":
                        if (Convert.ToBoolean(Read(main, Read(main, null, "Instance"), "LoadingScreenOpen")))
                            throw new InvalidOperationException("Клиент ещё загружается; дождитесь status с loading=false.");
                        if (value.Contains('\n') || value.Contains('\r')) throw new ArgumentException("Одна команда должна занимать одну физическую строку.");
                        console.GetMethod("ExecuteCommand", Flags, null, new[] { typeof(string) }, null).Invoke(null, new object[] { value });
                        saveLogsAt = DateTime.UtcNow.AddMilliseconds(500);
                        console.GetMethod("SaveLogs", Flags, null, Type.EmptyTypes, null)?.Invoke(null, null);
                        Reply(id, true, new { dispatched = value }); break;
                    case "lua":
                        if (Status()["luaCsState"]?.ToString() != "Running")
                            throw new InvalidOperationException("LuaCs ещё не в состоянии Running.");
                        if (value.Contains('\n') || value.Contains('\r')) throw new ArgumentException("Lua: используйте одну строку либо dofile.");
                        string escaped = value.Replace("\\", "\\\\").Replace("\"", "\\\"");
                        console.GetMethod("ExecuteCommand", Flags, null, new[] { typeof(string) }, null).Invoke(null, new object[] { "cl_lua \"" + escaped + "\"" });
                        saveLogsAt = DateTime.UtcNow.AddMilliseconds(500);
                        console.GetMethod("SaveLogs", Flags, null, Type.EmptyTypes, null)?.Invoke(null, null);
                        Reply(id, true, new { dispatched = "cl_lua", source = value }); break;
                    case "screenshot":
                        if (capture) throw new InvalidOperationException("Предыдущий захват ещё выполняется.");
                        capture = true; frames = 2; captureId = id; break;
                    case "preview-fixture":
                        if (capture) throw new InvalidOperationException("Предыдущий захват ещё выполняется.");
                        if (Status()["luaCsState"]?.ToString() != "Running") throw new InvalidOperationException("LuaCs ещё не в состоянии Running.");
                        previewFixture = true; capture = true; frames = 2; captureId = id; break;
                    case "exit":
                        Reply(id, true, "Завершение собственного dev-процесса.");
                        ((Game)Read(main, null, "Instance")).Exit(); break;
                    default: throw new ArgumentException("Неизвестная команда: " + command);
                }
            }
            catch (Exception ex) { Log(ex.ToString()); Reply(id, false, ex.ToString()); }
            finally { File.Delete(path); }
        }
    }

    public static void Draw(object __instance)
    {
        if (!capture || frames-- > 0) return;
        capture = false;
        try
        {
            var device = ((Game)__instance).GraphicsDevice;
            if (previewFixture)
            {
                previewFixture = false;
                RenderPreviewFixture(device, captureId);
                return;
            }
            int width = device.PresentationParameters.BackBufferWidth;
            int height = device.PresentationParameters.BackBufferHeight;
            var pixels = new Color[width * height];
            device.GetBackBufferData(pixels);
            using var texture = new Texture2D(device, width, height);
            texture.SetData(pixels);
            string path = Path.Combine(Ipc, captureId + ".png");
            using (var stream = File.Create(path)) texture.SaveAsPng(stream, width, height);
            Reply(captureId, true, new { path, width, height, afterDrawFrames = 2 });
        }
        catch (Exception ex) { Reply(captureId, false, ex.ToString()); }
    }

    static void RenderPreviewFixture(GraphicsDevice device, string id)
    {
        string directory = Path.Combine(Root, "LocalMods", "medical-icons", "CSharp", "Client", "Images", "fixtures");
        JsonNode plan = JsonNode.Parse(File.ReadAllText(Path.Combine(directory, "preview_plan.json")));
        plan["base_path"] = Path.Combine(directory, plan["base_path"].GetValue<string>());
        foreach (JsonNode operation in plan["operations"].AsArray())
            operation["atlas_path"] = Path.Combine(directory, operation["atlas_path"].GetValue<string>());
        using var expected = JsonDocument.Parse(File.ReadAllText(Path.Combine(directory, "preview_expected.json")));
        int width = expected.RootElement.GetProperty("width").GetInt32();
        int height = expected.RootElement.GetProperty("height").GetInt32();
        var reference = expected.RootElement.GetProperty("pixels").EnumerateArray().Select(pixel => pixel.EnumerateArray().Select(c => c.GetInt32()).ToArray()).ToArray();
        var backend = AppDomain.CurrentDomain.GetAssemblies().Select(a => a.GetType("MedicalIcons.V21.Images.ImageBackend")).First(t => t != null);
        using var engine = (IDisposable)backend.GetMethod("CreatePreviewRenderer").Invoke(null, null);
        using var surface = (IDisposable)engine.GetType().GetMethod("Create").Invoke(engine, new object[] { plan.ToJsonString(), width, height });
        var texture = (Texture2D)surface.GetType().GetField("texture", BindingFlags.NonPublic | BindingFlags.Instance).GetValue(surface);
        var raw = new Color[width * height];
        texture.GetData(raw);
        for (int index = 0; index < raw.Length; index++)
        {
            var color = raw[index];
            var value = reference[index];
            if (color.R != value[0] || color.G != value[1] || color.B != value[2] || color.A != value[3])
                throw new InvalidDataException("Preview texture RGBA не совпал, пиксель " + index);
        }
        using var target = new RenderTarget2D(device, width, height, false, SurfaceFormat.Color, DepthFormat.None);
        var previous = device.GetRenderTargets();
        try
        {
            device.SetRenderTarget(target);
            device.Clear(Color.Black);
            using var batch = new SpriteBatch(device);
            // Тот же default Begin установленного MonoGame, что использует GUI.
            batch.Begin();
            surface.GetType().GetMethod("Draw").Invoke(surface, new object[] { batch, 0, 0 });
            batch.End();
        }
        finally { device.SetRenderTargets(previous); }
        var drawn = new Color[width * height];
        target.GetData(drawn);
        string path = Path.Combine(Ipc, id + ".preview.png");
        using (var stream = File.Create(path)) target.SaveAsPng(stream, width, height);
        for (int index = 0; index < drawn.Length; index++)
        {
            var value = reference[index];
            var color = drawn[index];
            int[] actual = { color.R, color.G, color.B };
            for (int channel = 0; channel < 3; channel++)
                if (Math.Abs(actual[channel] - value[channel] * value[3] / 255.0) > 1)
                    throw new InvalidDataException("Preview GPU alpha/NN не совпал, пиксель " + index + ", канал " + channel + "; PNG " + path);
            if (color.A != 255) throw new InvalidDataException("Preview GPU alpha на чёрном фоне не равна 255.");
        }
        Reply(id, true, new { path, width, height, rawRgbaMatched = raw.Length, gpuDrawMatched = drawn.Length, gpuTolerance = 1, background = "black", drawScale = 1 });
    }
}
