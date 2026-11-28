using System;
using System.ComponentModel;
using System.Diagnostics;
using System.Drawing;
using System.Drawing.Imaging;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Security.Cryptography;
using System.Text;
using System.Threading;
using System.Collections.Generic;
using System.Xml;
using System.Xml.Linq;
using Microsoft.Win32;

namespace LanTrans {
    // Driver settings stay on the receiving computer; peers only choose a named quality.
    internal sealed class PhotoPrintProfile {
        internal string Printer, Driver, DriverVersion, Machine;
        internal string Name = "图片打印", Id = Guid.NewGuid().ToString("N");
        internal byte[] Mode;
        internal static string MachineKey() {
            using (var key = Registry.LocalMachine.OpenSubKey(@"SOFTWARE\Microsoft\Cryptography"))
            using (var hash = SHA256.Create()) {
                string value = key == null ? null : key.GetValue("MachineGuid") as string;
                if (String.IsNullOrEmpty(value)) throw new IOException("无法确认打印接收机的身份。");
                return Convert.ToBase64String(hash.ComputeHash(Encoding.UTF8.GetBytes(value)));
            }
        }
        internal void Save(string path) {
            NativePhotoPrinter.CheckMode(Mode);
            var xml = new XElement("photo-print", new XAttribute("version", 2), new XAttribute("preset", Name), new XAttribute("id", Id),
                new XAttribute("printer", Printer), new XAttribute("driver", Driver), new XAttribute("driverVersion", DriverVersion),
                new XAttribute("machine", Machine), new XElement("devmode", Convert.ToBase64String(Mode)));
            Directory.CreateDirectory(Path.GetDirectoryName(Path.GetFullPath(path)));
            string temp = path + ".tmp";
            using (var stream = new FileStream(temp, FileMode.Create, FileAccess.Write, FileShare.None)) { xml.Save(stream); stream.Flush(true); }
            if (File.Exists(path)) File.Replace(temp, path, null); else File.Move(temp, path);
        }
        internal static PhotoPrintProfile Load(string path) {
            if (!File.Exists(path)) throw new IOException("本机尚未绑定这个图片打印预设。");
            if (new FileInfo(path).Length > 8 * 1024 * 1024) throw new IOException("打印预设文件过大。");
            XElement xml;
            using (var reader = XmlReader.Create(path, new XmlReaderSettings { DtdProcessing = DtdProcessing.Prohibit, XmlResolver = null, MaxCharactersInDocument = 8 * 1024 * 1024 })) xml = XElement.Load(reader);
            if (xml.Name != "photo-print" || ((string)xml.Attribute("version") != "1" && (string)xml.Attribute("version") != "2")) throw new IOException("打印预设格式不受支持。");
            var profile = new PhotoPrintProfile { Printer = (string)xml.Attribute("printer"), Driver = (string)xml.Attribute("driver"), DriverVersion = (string)xml.Attribute("driverVersion"), Machine = (string)xml.Attribute("machine"), Mode = Convert.FromBase64String((string)xml.Element("devmode") ?? "") };
            if (!String.Equals(profile.Machine, MachineKey(), StringComparison.Ordinal)) throw new IOException("此打印预设属于另一台电脑，请在本机重新配置。");
            profile.Name = (string)xml.Attribute("preset") ?? "图片打印"; profile.Id = (string)xml.Attribute("id") ?? profile.Id;
            if (String.IsNullOrWhiteSpace(profile.Printer)) throw new IOException("打印预设未绑定打印机。");
            NativePhotoPrinter.CheckMode(profile.Mode); return profile;
        }
    }

    internal static class NativePhotoPrinter {
        private static int busy;
        internal static bool IsBusy { get { return Volatile.Read(ref busy) != 0; } }
        internal sealed class PrintResult { internal string Printer; internal int JobId; }
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct DriverInfo { internal uint Version; internal IntPtr Name, Environment, DriverPath, DataFile, ConfigFile; }
        [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
        private struct DocInfo { internal int Size; [MarshalAs(UnmanagedType.LPWStr)] internal string Name; [MarshalAs(UnmanagedType.LPWStr)] internal string Output; [MarshalAs(UnmanagedType.LPWStr)] internal string DataType; internal uint Type; }
        [StructLayout(LayoutKind.Sequential)]
        private struct BitmapInfo { internal uint Size; internal int Width, Height; internal ushort Planes, Bits; internal uint Compression, ImageSize; internal int XPels, YPels; internal uint Colors, Important; }
        [DllImport("winspool.drv", CharSet = CharSet.Unicode, SetLastError = true)] private static extern bool OpenPrinter(string name, out IntPtr printer, IntPtr defaults);
        [DllImport("winspool.drv", SetLastError = true)] private static extern bool ClosePrinter(IntPtr printer);
        [DllImport("winspool.drv", CharSet = CharSet.Unicode, SetLastError = true)] private static extern bool GetPrinterDriver(IntPtr printer, string environment, uint level, IntPtr buffer, uint length, out uint needed);
        [DllImport("winspool.drv", CharSet = CharSet.Unicode)] private static extern int DocumentProperties(IntPtr owner, IntPtr printer, string name, IntPtr output, IntPtr input, uint mode);
        [DllImport("gdi32.dll", CharSet = CharSet.Unicode, SetLastError = true)] private static extern IntPtr CreateDC(string driver, string device, string output, IntPtr mode);
        [DllImport("gdi32.dll")] private static extern bool DeleteDC(IntPtr dc);
        [DllImport("gdi32.dll")] private static extern int GetDeviceCaps(IntPtr dc, int index);
        [DllImport("gdi32.dll", CharSet = CharSet.Unicode, SetLastError = true)] private static extern int StartDoc(IntPtr dc, ref DocInfo doc);
        [DllImport("gdi32.dll", SetLastError = true)] private static extern int StartPage(IntPtr dc);
        [DllImport("gdi32.dll", SetLastError = true)] private static extern int EndPage(IntPtr dc);
        [DllImport("gdi32.dll", SetLastError = true)] private static extern int EndDoc(IntPtr dc);
        [DllImport("gdi32.dll")] private static extern int AbortDoc(IntPtr dc);
        [DllImport("gdi32.dll")] private static extern int SetStretchBltMode(IntPtr dc, int mode);
        [DllImport("gdi32.dll")] private static extern bool SetBrushOrgEx(IntPtr dc, int x, int y, IntPtr previous);
        [DllImport("gdi32.dll", SetLastError = true)] private static extern int StretchDIBits(IntPtr dc, int x, int y, int width, int height, int sx, int sy, int sw, int sh, byte[] bits, ref BitmapInfo info, uint usage, uint operation);

        private static IntPtr Open(string name) {
            IntPtr printer; if (!OpenPrinter(name, out printer, IntPtr.Zero)) throw new Win32Exception(Marshal.GetLastWin32Error(), "无法打开打印机：" + name); return printer;
        }
        private static string[] Driver(IntPtr printer) {
            uint length; GetPrinterDriver(printer, null, 2, IntPtr.Zero, 0, out length);
            if (length == 0 || length > 1024 * 1024) throw new IOException("无法读取打印机驱动信息。");
            IntPtr buffer = Marshal.AllocHGlobal((int)length);
            try {
                if (!GetPrinterDriver(printer, null, 2, buffer, length, out length)) throw new Win32Exception(Marshal.GetLastWin32Error());
                var info = (DriverInfo)Marshal.PtrToStructure(buffer, typeof(DriverInfo));
                string name = Marshal.PtrToStringUni(info.Name), file = Marshal.PtrToStringUni(info.DriverPath);
                return new[] { name, info.Version.ToString(CultureInfo.InvariantCulture) + ":" + FileVersionInfo.GetVersionInfo(file).FileVersion };
            } finally { Marshal.FreeHGlobal(buffer); }
        }
        internal static void CheckMode(byte[] mode) {
            if (mode == null || mode.Length < 102 || mode.Length > 4 * 1024 * 1024) throw new IOException("打印配置数据无效。");
            int size = BitConverter.ToUInt16(mode, 68), extra = BitConverter.ToUInt16(mode, 70);
            if (size < 102 || size + extra != mode.Length) throw new IOException("打印机驱动配置长度无效。");
            uint fields = BitConverter.ToUInt32(mode, 72);
            if ((fields & 1) != 0 && (BitConverter.ToInt16(mode, 76) < 1 || BitConverter.ToInt16(mode, 76) > 2)) throw new IOException("打印方向无效。");
            if ((fields & 0x100) != 0 && BitConverter.ToInt16(mode, 86) < 1) throw new IOException("打印份数无效。");
        }
        private static byte[] Mode(IntPtr owner, IntPtr printer, string name, byte[] source, bool prompt) {
            int size = DocumentProperties(owner, printer, name, IntPtr.Zero, IntPtr.Zero, 0);
            if (size < 102 || size > 4 * 1024 * 1024) throw new IOException("无法获取打印机配置。");
            if (source != null && source.Length != size) throw new IOException("打印驱动已变化，请重新指定预设。");
            IntPtr output = Marshal.AllocHGlobal(size), input = IntPtr.Zero;
            try {
                if (source != null) { input = Marshal.AllocHGlobal(size); Marshal.Copy(source, 0, input, size); }
                int code = DocumentProperties(owner, printer, name, output, input, (uint)(2 | (source == null ? 0 : 8) | (prompt ? 4 : 0)));
                if (code == 2) throw new OperationCanceledException("已取消打印预设配置。");
                if (code != 1) throw new IOException("打印机驱动未接受照片预设。");
                byte[] bytes = new byte[size]; Marshal.Copy(output, bytes, 0, size);
                int actual = BitConverter.ToUInt16(bytes, 68) + BitConverter.ToUInt16(bytes, 70);
                if (actual < 102 || actual > size) throw new IOException("驱动返回的配置无效。");
                if (actual != size) Array.Resize(ref bytes, actual);
                return bytes;
            } finally { if (input != IntPtr.Zero) Marshal.FreeHGlobal(input); Marshal.FreeHGlobal(output); }
        }
        internal static PhotoPrintProfile Capture(IntPtr owner, string name) {
            if (String.IsNullOrWhiteSpace(name)) throw new IOException("请先选择打印机。");
            IntPtr printer = Open(name);
            try {
                var driver = Driver(printer); var current = Mode(owner, printer, name, null, false);
                var selected = Mode(owner, printer, name, current, true); CheckMode(selected);
                return new PhotoPrintProfile { Printer = name, Driver = driver[0], DriverVersion = driver[1], Machine = PhotoPrintProfile.MachineKey(), Mode = selected };
            } finally { ClosePrinter(printer); }
        }
        internal static byte[] Validate(PhotoPrintProfile profile) {
            CheckMode(profile.Mode); IntPtr printer = Open(profile.Printer);
            try {
                var driver = Driver(printer);
                if (driver[0] != profile.Driver || driver[1] != profile.DriverVersion) throw new IOException("打印驱动已更换，请重新指定预设。");
                var mode = Mode(IntPtr.Zero, printer, profile.Printer, profile.Mode, false); CheckMode(mode);
                // Drivers may normalize private bytes. Reject changes to public job settings,
                // while keeping the opaque, driver-validated private data intact.
                for (int index = 72; index < Math.Min(102, Math.Min(mode.Length, profile.Mode.Length)); index++)
                    if (mode[index] != profile.Mode[index]) throw new IOException("驱动调整了纸张、方向或份数等设置，请重新指定预设。");
                return mode;
            } finally { ClosePrinter(printer); }
        }
        internal static string InspectDevice(PhotoPrintProfile profile) {
            byte[] mode = Validate(profile); IntPtr buffer = Marshal.AllocHGlobal(mode.Length), dc = IntPtr.Zero;
            try {
                Marshal.Copy(mode, 0, buffer, mode.Length); dc = CreateDC("WINSPOOL", profile.Printer, null, buffer);
                if (dc == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error(), "无法创建打印机绘图环境。");
                int dx = GetDeviceCaps(dc, 88), dy = GetDeviceCaps(dc, 90), width = GetDeviceCaps(dc, 8), height = GetDeviceCaps(dc, 10);
                Fit(100, 100, width, height, dx, dy);
                return String.Format(CultureInfo.InvariantCulture, "dpi={0}x{1} printable={2}x{3} pageMm={4:0.0}x{5:0.0}", dx, dy, width, height, GetDeviceCaps(dc, 110) * 25.4 / dx, GetDeviceCaps(dc, 111) * 25.4 / dy);
            } finally { if (dc != IntPtr.Zero) DeleteDC(dc); Marshal.FreeHGlobal(buffer); }
        }
        internal static Rectangle Fit(int width, int height, int paperWidth, int paperHeight, int dpiX, int dpiY) {
            if (width <= 0 || height <= 0 || paperWidth <= 0 || paperHeight <= 0 || dpiX <= 0 || dpiY <= 0) throw new IOException("图片或可打印区域尺寸无效。");
            // Epson quality modes can use different horizontal/vertical resolutions.
            double scale = Math.Min((double)paperWidth / dpiX / width, (double)paperHeight / dpiY / height);
            int w = Math.Max(1, Math.Min(paperWidth, (int)Math.Round(width * scale * dpiX))), h = Math.Max(1, Math.Min(paperHeight, (int)Math.Round(height * scale * dpiY)));
            return new Rectangle((paperWidth - w) / 2, (paperHeight - h) / 2, w, h);
        }
        internal static Bitmap LoadOriginal(string path) {
            if (new FileInfo(path).Length > 50L * 1024 * 1024) throw new IOException("打印图片不能超过 50 MB。");
            using (var stream = new FileStream(path, FileMode.Open, FileAccess.Read, FileShare.Read))
            using (var source = Image.FromStream(stream, true, true)) {
                if ((long)source.Width * source.Height > 40000000L) throw new IOException("图片尺寸过大。");
                if (Array.IndexOf(source.PropertyIdList, 0x112) >= 0) {
                    byte[] value = source.GetPropertyItem(0x112).Value; int orientation = value.Length >= 2 ? BitConverter.ToUInt16(value, 0) : 1;
                    var rotations = new[] { RotateFlipType.RotateNoneFlipNone, RotateFlipType.RotateNoneFlipNone, RotateFlipType.RotateNoneFlipX, RotateFlipType.Rotate180FlipNone, RotateFlipType.Rotate180FlipX, RotateFlipType.Rotate90FlipX, RotateFlipType.Rotate90FlipNone, RotateFlipType.Rotate270FlipX, RotateFlipType.Rotate270FlipNone };
                    if (orientation >= 1 && orientation <= 8) source.RotateFlip(rotations[orientation]);
                }
                var bitmap = new Bitmap(source.Width, source.Height, PixelFormat.Format24bppRgb);
                try { using (var graphics = Graphics.FromImage(bitmap)) { graphics.Clear(Color.White); graphics.DrawImage(source, 0, 0, bitmap.Width, bitmap.Height); } return bitmap; }
                catch { bitmap.Dispose(); throw; }
            }
        }
        internal static void RotateForPrint(Bitmap bitmap, bool autoRotate) {
            if (autoRotate && bitmap.Width > bitmap.Height) bitmap.RotateFlip(RotateFlipType.Rotate90FlipNone);
        }
        internal static PrintResult Print(string path, PhotoPrintProfile profile, Action<int> started, bool autoRotate = false) {
            if (Interlocked.CompareExchange(ref busy, 1, 0) != 0) throw new IOException("另一张图片正在提交打印，请稍候。");
            try { return PrintCore(path, profile, started, autoRotate); }
            finally { Volatile.Write(ref busy, 0); }
        }
        private static PrintResult PrintCore(string path, PhotoPrintProfile profile, Action<int> started, bool autoRotate) {
            byte[] mode = Validate(profile); IntPtr memory = Marshal.AllocHGlobal(mode.Length), dc = IntPtr.Zero; int job = 0; bool submitted = false;
            try {
                Marshal.Copy(mode, 0, memory, mode.Length); dc = CreateDC("WINSPOOL", profile.Printer, null, memory);
                if (dc == IntPtr.Zero) throw new Win32Exception(Marshal.GetLastWin32Error(), "无法创建打印任务。");
                using (var bitmap = LoadOriginal(path)) {
                    RotateForPrint(bitmap, autoRotate);
                    Rectangle fit = Fit(bitmap.Width, bitmap.Height, GetDeviceCaps(dc, 8), GetDeviceCaps(dc, 10), GetDeviceCaps(dc, 88), GetDeviceCaps(dc, 90));
                    var doc = new DocInfo { Size = Marshal.SizeOf(typeof(DocInfo)), Name = "LanTrans - " + Path.GetFileName(path) };
                    job = StartDoc(dc, ref doc); if (job <= 0) throw new Win32Exception(Marshal.GetLastWin32Error(), "无法开始打印任务。");
                    if (started != null) started(job);
                    if (StartPage(dc) <= 0) throw new IOException("无法开始打印页面。");
                    var locked = bitmap.LockBits(new Rectangle(0, 0, bitmap.Width, bitmap.Height), ImageLockMode.ReadOnly, PixelFormat.Format24bppRgb);
                    try {
                        int stride = (bitmap.Width * 3 + 3) & ~3; byte[] pixels = new byte[checked(stride * bitmap.Height)];
                        for (int y = 0; y < bitmap.Height; y++) Marshal.Copy(IntPtr.Add(locked.Scan0, y * locked.Stride), pixels, y * stride, stride);
                        var info = new BitmapInfo { Size = 40, Width = bitmap.Width, Height = -bitmap.Height, Planes = 1, Bits = 24, ImageSize = (uint)pixels.Length };
                        SetStretchBltMode(dc, 4); SetBrushOrgEx(dc, 0, 0, IntPtr.Zero);
                        int lines = StretchDIBits(dc, fit.X, fit.Y, fit.Width, fit.Height, 0, 0, bitmap.Width, bitmap.Height, pixels, ref info, 0, 0x00CC0020);
                        if (lines == 0 || lines == -1) throw new IOException("图片未能写入打印页面。");
                    } finally { bitmap.UnlockBits(locked); }
                    if (EndPage(dc) <= 0 || EndDoc(dc) <= 0) throw new IOException("打印任务的提交结果待核对，请先检查 Windows 打印队列，勿重复点击。");
                    submitted = true; return new PrintResult { JobId = job, Printer = profile.Printer };
                }
            } catch (Exception error) {
                if (job > 0) throw new IOException(error.Message + "（Windows 任务 " + job + "）", error); throw;
            } finally { if (dc != IntPtr.Zero) { if (job > 0 && !submitted) AbortDoc(dc); DeleteDC(dc); } Marshal.FreeHGlobal(memory); }
        }
    }
}
