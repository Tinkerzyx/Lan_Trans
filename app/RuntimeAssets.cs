using System;
using System.IO;
using System.IO.Compression;
using System.Reflection;
using System.Security.Cryptography;
using System.Threading;

[assembly: System.Runtime.Versioning.TargetFramework(".NETFramework,Version=v4.8", FrameworkDisplayName = ".NET Framework 4.8")]

namespace LanTrans {
    internal static class RuntimeAssets {
        private static readonly System.Collections.Generic.Dictionary<string, System.Windows.Media.DrawingImage> vectorIcons = new System.Collections.Generic.Dictionary<string, System.Windows.Media.DrawingImage>();
        private static System.Windows.Media.DrawingImage VectorIcon(string name) {
            System.Windows.Media.DrawingImage image;
            if (!vectorIcons.TryGetValue(name, out image)) {
                using (var source = typeof(RuntimeAssets).Assembly.GetManifestResourceStream("LanTrans." + name + ".xaml"))
                    image = (System.Windows.Media.DrawingImage)System.Windows.Markup.XamlReader.Load(source);
                image.Freeze();
                vectorIcons.Add(name, image);
            }
            return image;
        }
        internal static System.Windows.Media.DrawingImage FileIcon() { return VectorIcon("File"); }
        internal static System.Windows.Media.DrawingImage ImageIcon() { return VectorIcon("Image"); }
        internal static System.Windows.Media.DrawingImage AddFileIcon() { return VectorIcon("FileAdd"); }
        internal static System.Windows.Media.DrawingImage AddImageIcon() { return VectorIcon("ImageAdd"); }
        internal static System.Windows.Media.DrawingImage AddFolderIcon() { return VectorIcon("FolderAdd"); }
        internal static System.Windows.Media.DrawingImage SettingsIcon() { return VectorIcon("Settings"); }
        internal static System.Windows.Media.DrawingImage RefreshIcon() { return VectorIcon("Refresh"); }
        internal static System.Windows.Media.DrawingImage AddContactIcon() { return VectorIcon("AddContact"); }
        private static System.Windows.Media.DrawingImage folderIcon;
        internal static System.Windows.Media.DrawingImage FolderIcon() {
            if (folderIcon == null) {
                using (var source = typeof(RuntimeAssets).Assembly.GetManifestResourceStream("LanTrans.Folder.xaml")) {
                    folderIcon = (System.Windows.Media.DrawingImage)System.Windows.Markup.XamlReader.Load(source);
                    folderIcon.Freeze();
                }
            }
            return folderIcon;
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
            var size = System.Windows.Forms.SystemInformation.SmallIconSize;
            using (var source = typeof(RuntimeAssets).Assembly.GetManifestResourceStream("LanTrans.Icon.ico")) {
                using (var icon = new System.Drawing.Icon(source, size)) {
                    if (icon.Size == size) return (System.Drawing.Icon)icon.Clone();
                }
                // ICO frame selection may fall back to 16px for fractional DPI
                // sizes such as 20px. Downsample a larger official frame instead.
                source.Position = 0;
                int frame = 32;
                while (frame < Math.Max(size.Width, size.Height) && frame < 256) frame *= 2;
                using (var icon = new System.Drawing.Icon(source, new System.Drawing.Size(frame, frame)))
                using (var image = icon.ToBitmap())
                using (var bitmap = new System.Drawing.Bitmap(size.Width, size.Height, System.Drawing.Imaging.PixelFormat.Format32bppArgb)) {
                    using (var graphics = System.Drawing.Graphics.FromImage(bitmap)) {
                        graphics.CompositingMode = System.Drawing.Drawing2D.CompositingMode.SourceCopy;
                        graphics.InterpolationMode = System.Drawing.Drawing2D.InterpolationMode.HighQualityBicubic;
                        graphics.PixelOffsetMode = System.Drawing.Drawing2D.PixelOffsetMode.HighQuality;
                        graphics.DrawImage(image, new System.Drawing.Rectangle(System.Drawing.Point.Empty, size));
                    }
                    IntPtr handle = bitmap.GetHicon();
                    try { using (var resized = System.Drawing.Icon.FromHandle(handle)) return (System.Drawing.Icon)resized.Clone(); }
                    finally { DestroyIcon(handle); }
                }
            }
        }
        [System.Runtime.InteropServices.DllImport("user32.dll")]
        private static extern bool DestroyIcon(IntPtr icon);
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
