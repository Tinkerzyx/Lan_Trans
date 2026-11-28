using System;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Text;
using System.Windows.Media.Imaging;

namespace LanTrans {
    internal sealed class ImageStore {
        internal const long MaxBytes = 50 * 1024 * 1024;
        internal const long MaxPixels = 40000000;
        internal const long CacheBudget = 256 * 1024 * 1024;
        internal readonly string Root;
        internal ImageStore(string root) { Root = Path.GetFullPath(root).TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar; }
        internal static bool Supports(string path) {
            string extension = Path.GetExtension(path).ToLowerInvariant();
            return extension == ".png" || extension == ".jpg" || extension == ".jpeg" || extension == ".gif" || extension == ".bmp";
        }
        internal bool Owns(string path) {
            return !String.IsNullOrEmpty(path) && Path.GetFullPath(path).StartsWith(Root, StringComparison.OrdinalIgnoreCase);
        }
        internal void CheckBudget(long bytes) {
            if (bytes <= 0 || bytes > MaxBytes) throw new IOException("单张图片需大于 0 且不超过 50 MB。");
            long used = Directory.Exists(Root) ? Directory.EnumerateFiles(Root, "*", SearchOption.AllDirectories).Sum(path => new FileInfo(path).Length) : 0;
            if (used + bytes > CacheBudget) throw new IOException("图片缓存已达 256 MB 上限。请在设置中打开图片缓存目录，保存需要的图片并清理后重试。");
        }
        internal string NewDirectory(string id) {
            string key;
            using (var hash = SHA256.Create()) key = BitConverter.ToString(hash.ComputeHash(Encoding.UTF8.GetBytes(id))).Replace("-", "").Substring(0, 24);
            string directory = Path.Combine(Root, key, Guid.NewGuid().ToString("N").Substring(0, 12));
            Directory.CreateDirectory(directory);
            return directory;
        }
        internal static BitmapSource Load(string path, int edge) {
            if (!Supports(path)) throw new IOException("支持 PNG、JPEG、GIF 和 BMP 图片。");
            using (var source = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read)) {
                if (source.Length <= 0 || source.Length > MaxBytes) throw new IOException("单张图片不能超过 50 MB。");
                var decoder = BitmapDecoder.Create(source, BitmapCreateOptions.DelayCreation, BitmapCacheOption.None);
                string extension = Path.GetExtension(path).ToLowerInvariant();
                bool format = decoder is PngBitmapDecoder && extension == ".png" || decoder is JpegBitmapDecoder && (extension == ".jpg" || extension == ".jpeg") || decoder is GifBitmapDecoder && extension == ".gif" || decoder is BmpBitmapDecoder && extension == ".bmp";
                if (!format || decoder.Frames.Count == 0) throw new IOException("图片内容与格式不符。");
                var frame = decoder.Frames[0];
                int width = frame.PixelWidth, height = frame.PixelHeight;
                if (width <= 0 || height <= 0 || (long)width * height > MaxPixels) throw new IOException("图片尺寸不能超过 4000 万像素。");
                source.Position = 0;
                var image = new BitmapImage();
                image.BeginInit();
                image.CacheOption = BitmapCacheOption.OnLoad;
                image.StreamSource = source;
                if (width >= height) image.DecodePixelWidth = Math.Min(width, edge); else image.DecodePixelHeight = Math.Min(height, edge);
                image.EndInit();
                image.Freeze();
                return image;
            }
        }
        internal string Import(string path) {
            CheckBudget(new FileInfo(path).Length);
            string directory = NewDirectory("sent");
            string target = Path.Combine(directory, Path.GetFileName(path));
            try { File.Copy(path, target, false); Load(target, 360); return target; }
            catch { Directory.Delete(directory, true); throw; }
        }
        internal string Paste(BitmapSource image) {
            if (image == null || (long)image.PixelWidth * image.PixelHeight > MaxPixels) throw new IOException("剪贴板图片过大。");
            string directory = NewDirectory("clipboard");
            string path = Path.Combine(directory, "截图-" + DateTime.Now.ToString("yyyyMMdd-HHmmss") + ".png");
            try {
                using (var memory = new MemoryStream()) {
                    var encoder = new PngBitmapEncoder(); encoder.Frames.Add(BitmapFrame.Create(image)); encoder.Save(memory);
                    CheckBudget(memory.Length);
                    File.WriteAllBytes(path, memory.ToArray());
                }
                return path;
            } catch { Directory.Delete(directory, true); throw; }
        }
        internal static void SaveCopy(string source, string destination, bool overwrite) {
            Load(source, 1);
            File.Copy(source, destination, overwrite);
        }
    }
}
