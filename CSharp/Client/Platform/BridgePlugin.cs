using System;
using Barotrauma.LuaCs;
using MedicalIcons.V21.Files;
using MedicalIcons.V21.Images;
using MoonSharp.Interpreter;

namespace MedicalIcons.V21.Platform
{
    // Регистрирует только собственные примитивы; состояние и решения мода остаются в Lua.
    public sealed class BridgePlugin : IAssemblyPlugin
    {
        private static readonly Type[] ExportedTypes =
        {
            typeof(ImageBackend), typeof(PreviewRenderer), typeof(PreviewSurface),
            typeof(TextFiles), typeof(ClientPlatform)
        };

        public void Initialize()
        {
            foreach (var type in ExportedTypes) UserData.RegisterType(type);
        }

        public void PreInitPatching() { }
        public void OnLoadCompleted() { }

        public void Dispose()
        {
            foreach (var type in ExportedTypes) UserData.UnregisterType(type, true);
        }
    }

    public static class ClientPlatform
    {
        public static string DefaultSaveFolder => Barotrauma.SaveUtil.DefaultSaveFolder;

        public static void OpenUrl(string url)
        {
            if (!Uri.TryCreate(url, UriKind.Absolute, out var parsed) ||
                (parsed.Scheme != Uri.UriSchemeHttps && parsed.Scheme != Uri.UriSchemeHttp))
                throw new ArgumentException("Разрешены только HTTP(S) ссылки.");
            Barotrauma.ToolBox.OpenFileWithShell(url);
        }
    }
}
