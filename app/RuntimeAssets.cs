using System;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Security.Cryptography;
using System.Threading;

[assembly: System.Runtime.Versioning.TargetFramework(".NETFramework,Version=v4.8", FrameworkDisplayName = ".NET Framework 4.8")]

namespace LanTrans {
    internal static class RuntimeAssets {
        internal static System.Windows.Media.Imaging.BitmapFrame FolderIcon() {
    using(var source=typeof(RuntimeAssets).Assembly.GetManifestResourceStream("LanTrans.Folder.png")) {
        var icon=System.Windows.Media.Imaging.BitmapFrame.Create(source,System.Windows.Media.Imaging.BitmapCreateOptions.None,System.Windows.Media.Imaging.BitmapCacheOption.OnLoad); icon.Freeze(); return icon;
    }
}
private static System.Windows.Media.Imaging.BitmapFrame printIcon;
        internal static System.Windows.Media.Imaging.BitmapFrame PrintIcon() {
            if(printIcon==null) using(var source=typeof(RuntimeAssets).Assembly.GetManifestResourceStream("LanTrans.Print.png")) {
                var image=System.Windows.Media.Imaging.BitmapFrame.Create(source,System.Windows.Media.Imaging.BitmapCreateOptions.None,System.Windows.Media.Imaging.BitmapCacheOption.OnLoad); image.Freeze(); printIcon=image;
            }
            return printIcon;
        }
        internal static System.Windows.Media.Imaging.BitmapFrame WindowIcon() {
            using (var source = typeof(RuntimeAssets).Assembly.GetManifestResourceStream("LanTrans.Icon.ico")) {
                var icon = System.Windows.Media.Imaging.BitmapFrame.Create(source, System.Windows.Media.Imaging.BitmapCreateOptions.None, System.Windows.Media.Imaging.BitmapCacheOption.OnLoad);
                icon.Freeze();
                return icon;
            }
        }
        internal static System.Drawing.Icon TrayIcon() {
            using (var source = typeof(RuntimeAssets).Assembly.GetManifestResourceStream("LanTrans.Icon.ico"))
            using (var icon = new System.Drawing.Icon(source, System.Windows.Forms.SystemInformation.SmallIconSize))
                return (System.Drawing.Icon)icon.Clone();
        }
        internal sealed class DialogOwner : System.Windows.Forms.IWin32Window {
            public IntPtr Handle { get; private set; }
            internal DialogOwner(System.Windows.Window owner) {
                if (owner == null) throw new ArgumentNullException("owner");
                Handle = new System.Windows.Interop.WindowInteropHelper(owner).EnsureHandle();
            }
        }
        internal static bool TryAcquireInstance(out Mutex instance) {
            instance = null;
            try {
                bool created;
                var candidate = new Mutex(true, "Global\\LanTrans.SingleMachine", out created);
                if (!created) { candidate.Dispose(); return false; }
                instance = candidate;
                return true;
            } catch (UnauthorizedAccessException) { return false; }
        }
        private static byte[] EngineBytes() {
            using (var source = typeof(RuntimeAssets).Assembly.GetManifestResourceStream("LanTrans.Engine.dll.gz")) {
                if (source == null) throw new IOException("程序缺少内置引擎资源，请重新获取完整的 LanTrans.exe。");
                using (var compressed = new GZipStream(source, CompressionMode.Decompress))
                using (var output = new MemoryStream()) { compressed.CopyTo(output); return output.ToArray(); }
            }
        }
        private static string Hash(byte[] bytes) {
            using (var digest = SHA256.Create()) return BitConverter.ToString(digest.ComputeHash(bytes)).Replace("-", "").ToLowerInvariant();
        }
        private static bool Matches(string path, string expected) {
            return File.Exists(path) && Hash(File.ReadAllBytes(path)) == expected;
        }
        internal static string EnsureEnginePath(string cacheRoot = null) {
            byte[] bytes = EngineBytes();
            string hash = Hash(bytes);
            string root = cacheRoot ?? Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "LanTrans", "runtime");
            string directory = Path.Combine(root, hash);
            string path = Path.Combine(directory, "LanTrans.Engine.dll");
            using (var mutex = new Mutex(false, "Local\\LanTrans.Runtime." + hash)) {
                bool acquired = false;
                try {
                    try { acquired = mutex.WaitOne(TimeSpan.FromSeconds(30)); }
                    catch (AbandonedMutexException) { acquired = true; }
                    if (!acquired) throw new IOException("内置引擎缓存正在被其他实例准备，请稍后重试。");
                    Directory.CreateDirectory(directory);
                    if (Matches(path, hash)) return path;
                    string temporary = path + "." + Guid.NewGuid().ToString("N") + ".tmp";
                    try {
                        File.WriteAllBytes(temporary, bytes);
                        if (File.Exists(path)) File.Replace(temporary, path, null);
                        else {
                            try { File.Move(temporary, path); }
                            catch (IOException) { if (!Matches(path, hash)) throw; }
                        }
                        if (!Matches(path, hash)) throw new IOException("内置引擎缓存校验失败。");
                        return path;
                    } finally { if (File.Exists(temporary)) File.Delete(temporary); }
                } finally { if (acquired) mutex.ReleaseMutex(); }
            }
        }
        internal static bool FrameworkAvailable() {
            using (var registry = Microsoft.Win32.RegistryKey.OpenBaseKey(Microsoft.Win32.RegistryHive.LocalMachine, Microsoft.Win32.RegistryView.Registry32))
            using (var key = registry.OpenSubKey(@"SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full")) {
                return key != null && Convert.ToInt32(key.GetValue("Release", 0)) >= 528040;
            }
        }
        internal static string ReadText(string name) {
            using (var source = typeof(RuntimeAssets).Assembly.GetManifestResourceStream("LanTrans.Documents." + name)) {
                if (source == null) throw new IOException("程序缺少内置说明：" + name);
                using (var reader = new StreamReader(source, System.Text.Encoding.UTF8, true)) return reader.ReadToEnd();
            }
        }
    }
}
