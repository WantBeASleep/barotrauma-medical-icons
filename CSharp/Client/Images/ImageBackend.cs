using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Text.Json;
using Barotrauma;
using Microsoft.Xna.Framework;
using Microsoft.Xna.Framework.Graphics;

namespace MedicalIcons.V21.Images
{
    // Исполнитель примитивных операций с изображениями; планом и кэшем владеет Lua.
    public static class ImageBackend
    {
        private const string Algorithm = "medical-icons/nearest-source-over-cell-clip/1";
        internal sealed class Rect
        {
            public int X, Y, Width, Height;
        }
        internal sealed class Operation
        {
            public string Path = "";
            public Rect Source = new Rect(), Target = new Rect(), Clip = new Rect();
        }
        internal sealed class Plan
        {
            public string BasePath = "";
            public readonly List<Operation> Operations = new List<Operation>();
        }
        internal sealed class Pixels
        {
            public int Width, Height;
            public Color[] Data = Array.Empty<Color>();
        }

        public static PreviewRenderer CreatePreviewRenderer()
        {
            return new PreviewRenderer();
        }

        // Изображение уже собрано в координатах иконки; GUI получает готовые экранные пиксели.
        internal static Pixels ResizePreview(Pixels source, int width, int height)
        {
            if (width <= 0 || height <= 0) throw new ArgumentException("Размер предпросмотра должен быть положительным.");
            Color[] pixels = new Color[checked(width * height)];
            for (int y = 0; y < height; y++)
                for (int x = 0; x < width; x++)
                    pixels[y * width + x] = source.Data[(int)((long)y * source.Height / height) * source.Width + (int)((long)x * source.Width / width)];
            return new Pixels { Width = width, Height = height, Data = pixels };
        }

        public static string Fingerprint(string planJson)
        {
            Plan plan = Parse(planJson);
            return Hash(plan, ReadInputs(plan));
        }

        // Размеры PNG из IHDR без GPU; JSON сохраняет простой строковый контракт LuaCs.
        public static string GetImageDimensions(string path)
        {
            byte[] header;
            using (var stream = File.OpenRead(Path.GetFullPath(path)))
            using (var reader = new BinaryReader(stream))
                header = reader.ReadBytes(24);
            byte[] signature = { 137, 80, 78, 71, 13, 10, 26, 10, 0, 0, 0, 13, 73, 72, 68, 82 };
            if (header.Length != 24 || !header.Take(16).SequenceEqual(signature))
                throw new ArgumentException("Нужен PNG с заголовком IHDR.");
            long width = ((long)header[16] << 24) | ((long)header[17] << 16) | ((long)header[18] << 8) | header[19];
            long height = ((long)header[20] << 24) | ((long)header[21] << 16) | ((long)header[22] << 8) | header[23];
            if (width <= 0 || height <= 0 || width > int.MaxValue || height > int.MaxValue)
                throw new ArgumentException("Неверные размеры PNG.");
            return JsonSerializer.Serialize(new { width, height });
        }

        public static bool Exists(string path)
        {
            return File.Exists(Path.GetFullPath(path));
        }

        // Выполнять на клиентском главном потоке, где доступен GraphicsDevice.
        public static bool Compose(string planJson, string outputPath)
        {
            Plan plan = Parse(planJson);
            string output = Path.GetFullPath(outputPath);
            if (!Path.IsPathRooted(outputPath) || !string.Equals(Path.GetExtension(output), ".png", StringComparison.OrdinalIgnoreCase))
                throw new ArgumentException("Нужен абсолютный выходной путь PNG.");
            Dictionary<string, byte[]> inputs = ReadInputs(plan);
            if (inputs.Keys.Any(path => string.Equals(path, output, StringComparison.OrdinalIgnoreCase)))
                throw new ArgumentException("Выходной файл совпадает с входным.");
            string signature = Hash(plan, inputs);
            string basename = Path.GetFileNameWithoutExtension(output);
            if (basename.Length == 64 && basename.All(Uri.IsHexDigit) && !string.Equals(basename, signature, StringComparison.Ordinal))
                throw new IOException("Исходные PNG изменились после вычисления fingerprint.");
            if (File.Exists(output))
                throw new IOException("Неизменяемый выходной файл уже существует.");
            GraphicsDevice graphics = GetGraphicsDevice();
            Dictionary<string, Pixels> images = new Dictionary<string, Pixels>(StringComparer.Ordinal);
            foreach (var entry in inputs)
                images.Add(entry.Key, Load(graphics, entry.Value));
            Pixels original = images[plan.BasePath];
            Pixels atlas = new Pixels { Width = original.Width, Height = original.Height, Data = (Color[])original.Data.Clone() };
            foreach (Operation operation in plan.Operations)
                Blend(atlas, images[operation.Path], operation);
            string directory = Path.GetDirectoryName(output) ?? throw new ArgumentException("Нет выходного каталога.");
            Directory.CreateDirectory(directory);
            string temporary = Path.Combine(directory, "." + Path.GetFileName(output) + "." + Guid.NewGuid().ToString("N") + ".tmp");
            try
            {
                using (Texture2D texture = new Texture2D(graphics, atlas.Width, atlas.Height))
                {
                    texture.SetData(atlas.Data);
                    using (FileStream stream = new FileStream(temporary, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                    {
                        texture.SaveAsPng(stream, atlas.Width, atlas.Height);
                        stream.Flush(true);
                    }
                }
                File.Move(temporary, output);
                return true;
            }
            finally
            {
                if (File.Exists(temporary)) File.Delete(temporary);
            }
        }

        internal static Plan Parse(string json)
        {
            using (JsonDocument document = JsonDocument.Parse(json))
            {
                JsonElement root = document.RootElement;
                Plan plan = new Plan { BasePath = ReadPath(root.GetProperty("base_path")) };
                JsonElement operations = root.GetProperty("operations");
                // MoonSharp JSON кодирует пустую Lua-таблицу как {}.
                if (operations.ValueKind == JsonValueKind.Object && !operations.EnumerateObject().Any()) return plan;
                if (operations.ValueKind != JsonValueKind.Array) throw new ArgumentException("operations должен быть массивом.");
                foreach (JsonElement operation in operations.EnumerateArray())
                    plan.Operations.Add(new Operation {
                        Path = ReadPath(operation.GetProperty("atlas_path")),
                        Source = ReadRect(operation.GetProperty("source"), true),
                        Target = ReadRect(operation.GetProperty("target"), false),
                        Clip = ReadRect(operation.GetProperty("clip"), true)
                    });
                return plan;
            }
        }
        private static string ReadPath(JsonElement value)
        {
            string path = value.GetString();
            if (string.IsNullOrWhiteSpace(path)) throw new ArgumentException("Пустой путь PNG.");
            return Path.GetFullPath(path);
        }
        internal static Rect ReadRect(JsonElement value, bool nonnegative)
        {
            Rect rect = new Rect {
                X = value.GetProperty("x").GetInt32(), Y = value.GetProperty("y").GetInt32(),
                Width = value.GetProperty("width").GetInt32(), Height = value.GetProperty("height").GetInt32()
            };
            if (rect.Width <= 0 || rect.Height <= 0 || (nonnegative && (rect.X < 0 || rect.Y < 0)))
                throw new ArgumentException("Неверный прямоугольник PNG.");
            return rect;
        }
        private static Dictionary<string, byte[]> ReadInputs(Plan plan)
        {
            Dictionary<string, byte[]> files = new Dictionary<string, byte[]>(StringComparer.Ordinal);
            files.Add(plan.BasePath, File.ReadAllBytes(plan.BasePath));
            foreach (Operation operation in plan.Operations)
                if (!files.ContainsKey(operation.Path)) files.Add(operation.Path, File.ReadAllBytes(operation.Path));
            return files;
        }
        private static string Hash(Plan plan, Dictionary<string, byte[]> files)
        {
            using (MemoryStream stream = new MemoryStream())
            {
                using (BinaryWriter writer = new BinaryWriter(stream, Encoding.UTF8, true))
                {
                    writer.Write(Algorithm);
                    writer.Write(plan.BasePath);
                    writer.Write(plan.Operations.Count);
                    foreach (Operation operation in plan.Operations)
                    {
                        writer.Write(operation.Path);
                        WriteRect(writer, operation.Source); WriteRect(writer, operation.Target); WriteRect(writer, operation.Clip);
                    }
                    foreach (var entry in files.OrderBy(entry => entry.Key, StringComparer.Ordinal))
                    {
                        writer.Write(entry.Key); writer.Write(entry.Value.Length); writer.Write(entry.Value);
                    }
                }
                stream.Position = 0;
                using (SHA256 hash = SHA256.Create())
                    return BitConverter.ToString(hash.ComputeHash(stream)).Replace("-", "").ToLowerInvariant();
            }
        }
        private static void WriteRect(BinaryWriter writer, Rect rect)
        {
            writer.Write(rect.X); writer.Write(rect.Y); writer.Write(rect.Width); writer.Write(rect.Height);
        }
        internal static GraphicsDevice GetGraphicsDevice()
        {
            object instance = typeof(GameMain).GetProperty("Instance", BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Static)?.GetValue(null);
            if (instance == null) throw new InvalidOperationException("Клиент GameMain недоступен.");
            GraphicsDevice device = instance.GetType().GetProperty("GraphicsDevice", BindingFlags.Public | BindingFlags.NonPublic | BindingFlags.Instance)?.GetValue(instance) as GraphicsDevice;
            return device ?? throw new InvalidOperationException("GraphicsDevice недоступен.");
        }
        internal static Pixels Load(GraphicsDevice graphics, byte[] bytes)
        {
            using (MemoryStream stream = new MemoryStream(bytes, false))
            using (Texture2D texture = Texture2D.FromStream(graphics, stream))
            {
                Color[] pixels = new Color[checked(texture.Width * texture.Height)];
                texture.GetData(pixels);
                return new Pixels { Width = texture.Width, Height = texture.Height, Data = pixels };
            }
        }
        internal static void Blend(Pixels destination, Pixels source, Operation operation)
        {
            Rect src = operation.Source, target = operation.Target, clip = operation.Clip;
            if ((long)src.X + src.Width > source.Width || (long)src.Y + src.Height > source.Height)
                throw new ArgumentException("Источник вне PNG.");
            if ((long)clip.X + clip.Width > destination.Width || (long)clip.Y + clip.Height > destination.Height)
                throw new ArgumentException("Граница вне выходного PNG.");
            int left = Math.Max(target.X, clip.X), top = Math.Max(target.Y, clip.Y);
            int right = (int)Math.Min((long)target.X + target.Width, (long)clip.X + clip.Width);
            int bottom = (int)Math.Min((long)target.Y + target.Height, (long)clip.Y + clip.Height);
            for (int y = top; y < bottom; y++)
                for (int x = left; x < right; x++)
                {
                    int sx = src.X + (int)(((long)x - target.X) * src.Width / target.Width);
                    int sy = src.Y + (int)(((long)y - target.Y) * src.Height / target.Height);
                    int index = y * destination.Width + x;
                    destination.Data[index] = SourceOver(source.Data[sy * source.Width + sx], destination.Data[index]);
                }
        }
        private static Color SourceOver(Color source, Color destination)
        {
            if (source.A == 0) return destination;
            if (source.A == 255) return source;
            double sa = source.A / 255d, da = destination.A / 255d;
            double alpha = sa + da * (1 - sa);
            return new Color(
                Channel((source.R * sa + destination.R * da * (1 - sa)) / alpha),
                Channel((source.G * sa + destination.G * da * (1 - sa)) / alpha),
                Channel((source.B * sa + destination.B * da * (1 - sa)) / alpha), Channel(alpha * 255));
        }
        private static byte Channel(double value)
        {
            return (byte)Math.Max(0, Math.Min(255, (int)Math.Round(value, MidpointRounding.AwayFromZero)));
        }
    }

    // Один исполнитель на Lua painter: кэширует только неизменяемые CPU-пиксели входных PNG.
    public sealed class PreviewRenderer : IDisposable
    {
        private readonly Dictionary<string, ImageBackend.Pixels> sources = new Dictionary<string, ImageBackend.Pixels>(StringComparer.Ordinal);
        private readonly HashSet<PreviewSurface> surfaces = new HashSet<PreviewSurface>();
        private bool disposed;
        public int LiveSurfaceCount => surfaces.Count;
        public int SourceImageCount => sources.Count;

        public PreviewSurface Create(string requestJson, int width, int height)
        {
            if (disposed) throw new ObjectDisposedException(nameof(PreviewRenderer));
            ImageBackend.Plan plan = ImageBackend.Parse(requestJson);
            ImageBackend.Rect crop;
            using (JsonDocument document = JsonDocument.Parse(requestJson))
                crop = ImageBackend.ReadRect(document.RootElement.GetProperty("base_source"), true);
            ImageBackend.Pixels source = GetSource(plan.BasePath);
            if ((long)crop.X + crop.Width > source.Width || (long)crop.Y + crop.Height > source.Height)
                throw new ArgumentException("Фрагмент базы вне PNG.");
            Color[] pixels = new Color[checked(crop.Width * crop.Height)];
            for (int y = 0; y < crop.Height; y++)
                Array.Copy(source.Data, (crop.Y + y) * source.Width + crop.X, pixels, y * crop.Width, crop.Width);
            ImageBackend.Pixels icon = new ImageBackend.Pixels { Width = crop.Width, Height = crop.Height, Data = pixels };
            foreach (ImageBackend.Operation operation in plan.Operations)
                ImageBackend.Blend(icon, GetSource(operation.Path), operation);
            ImageBackend.Pixels resized = ImageBackend.ResizePreview(icon, width, height);
            Texture2D texture = new Texture2D(ImageBackend.GetGraphicsDevice(), width, height);
            try
            {
                // В установленном MonoGame Begin(null) использует NonPremultiplied: сохраняем straight RGBA.
                texture.SetData(resized.Data);
                PreviewSurface surface = new PreviewSurface(this, texture);
                surfaces.Add(surface);
                return surface;
            }
            catch
            {
                texture.Dispose();
                throw;
            }
        }

        private ImageBackend.Pixels GetSource(string path)
        {
            if (!sources.TryGetValue(path, out ImageBackend.Pixels pixels))
            {
                pixels = ImageBackend.Load(ImageBackend.GetGraphicsDevice(), File.ReadAllBytes(path));
                sources.Add(path, pixels);
            }
            return pixels;
        }
        internal void Release(PreviewSurface surface) { surfaces.Remove(surface); }
        public void Dispose()
        {
            if (disposed) return;
            disposed = true;
            foreach (PreviewSurface surface in surfaces.ToArray()) surface.Dispose();
            sources.Clear();
        }
    }

    // Ресурс принадлежит Lua LRU; размер Texture2D совпадает с экранным размером, Draw всегда 1:1.
    public sealed class PreviewSurface : IDisposable
    {
        private readonly PreviewRenderer owner;
        private readonly Texture2D texture;
        private bool disposed;
        public int Width { get; }
        public int Height { get; }
        internal PreviewSurface(PreviewRenderer owner, Texture2D texture)
        {
            this.owner = owner;
            this.texture = texture;
            Width = texture.Width;
            Height = texture.Height;
        }
        public void Draw(ISpriteBatch batch, int x, int y)
        {
            if (disposed) throw new ObjectDisposedException(nameof(PreviewSurface));
            batch.Draw(texture, new Vector2(x, y), null, Color.White, 0f, Vector2.Zero, Vector2.One, SpriteEffects.None, 0f);
        }
        public void Dispose()
        {
            if (disposed) return;
            disposed = true;
            try { texture.Dispose(); }
            finally { owner.Release(this); }
        }
    }

}
