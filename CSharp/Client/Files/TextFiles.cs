using System;
using System.IO;
using System.Text;

namespace MedicalIcons.V21.Files
{
    // Только файловые примитивы: путь и содержимое выбирает Lua.
    public static class TextFiles
    {
        public static string GetFullPath(string path)
        {
            return Path.GetFullPath(path);
        }

        public static string Read(string path)
        {
            path = Path.GetFullPath(path);
            return File.Exists(path) ? File.ReadAllText(path, Encoding.UTF8) : null;
        }

        public static bool WriteAtomic(string path, string text)
        {
            path = Path.GetFullPath(path);
            Directory.CreateDirectory(Path.GetDirectoryName(path));
            string temporary = path + "." + Guid.NewGuid().ToString("N") + ".tmp";
            try
            {
                using (var stream = new FileStream(temporary, FileMode.CreateNew, FileAccess.Write, FileShare.None))
                using (var writer = new StreamWriter(stream, new UTF8Encoding(false)))
                {
                    writer.Write(text);
                    writer.Flush();
                    stream.Flush(true);
                }
                File.Move(temporary, path, true);
                return true;
            }
            finally
            {
                if (File.Exists(temporary)) File.Delete(temporary);
            }
        }
    }
}
