using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Net;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Xml;
using System.Xml.Linq;
using System.Runtime.InteropServices;

namespace LanTrans.Distribution {
    internal static class UpdateProcess {
        [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Unicode)]
        private struct StartupInfo {
            internal int Size; internal string Reserved, Desktop, Title;
            internal int X,Y,XSize,YSize,XChars,YChars,Fill,Flags;
            internal short Show, ReservedSize; internal IntPtr ReservedData,Input,Output,Error;
        }
        [StructLayout(LayoutKind.Sequential)] private struct ProcessInfo { internal IntPtr Process,Thread; internal int Id,ThreadId; }
        [DllImport("kernel32.dll", CharSet=CharSet.Unicode, SetLastError=true)]
        private static extern bool CreateProcess(string app, StringBuilder command, IntPtr processSecurity, IntPtr threadSecurity, bool inherit, uint flags, IntPtr environment, string directory, ref StartupInfo startup, out ProcessInfo info);
        [DllImport("kernel32.dll")] private static extern bool CloseHandle(IntPtr value);
        internal static int Start(string executable, string arguments) {
            executable=Path.GetFullPath(executable);
            if(executable.IndexOf('"')>=0) throw new IOException("更新助手路径无效。");
            var startup=new StartupInfo { Size=Marshal.SizeOf(typeof(StartupInfo)) }; ProcessInfo info;
            if(!CreateProcess(executable,new StringBuilder("\""+executable+"\" "+arguments),IntPtr.Zero,IntPtr.Zero,false,0x08000000,IntPtr.Zero,Path.GetDirectoryName(executable),ref startup,out info))
                throw new System.ComponentModel.Win32Exception(Marshal.GetLastWin32Error(),"无法启动更新助手。");
            try { return info.Id; } finally { CloseHandle(info.Thread); CloseHandle(info.Process); }
        }
    }
    internal static class UpdatePort {
        internal static bool IsListening(int port) {
            var network=System.Net.NetworkInformation.IPGlobalProperties.GetIPGlobalProperties();
            return network.GetActiveUdpListeners().Any(p=>p.Port==port) || network.GetActiveTcpListeners().Any(p=>p.Port==port);
        }
        internal static void WaitUntilReleased(int port, TimeSpan timeout) {
            var elapsed=System.Diagnostics.Stopwatch.StartNew();
            while(IsListening(port)) {
                if(elapsed.Elapsed>=timeout) throw new IOException("端口 "+port+" 尚未释放，更新启动已暂停。未切换端口，也未结束其他程序。");
                System.Threading.Thread.Sleep(100);
            }
        }
    }
    internal sealed class Release {
        internal const string Origin = "https://glados-check-in-d0fljfnded272ad4-1441954144.tcloudbaseapp.com";
        internal const string Feed = Origin + "/lan_trans/updates/lan_latest.xml";
        internal string Version, Url, Hash, Signature;
        internal long Length;
        internal string SigningText { get { return "LanTrans/update/v1\n" + Version + "\n" + Url + "\n" + Length.ToString(System.Globalization.CultureInfo.InvariantCulture) + "\n" + Hash; } }
        internal static int VersionNumber(string version) {
            var parts = (version ?? "").Split('.');
            int major, minor, patch;
            if (parts.Length != 3 || !Int32.TryParse(parts[0], out major) || !Int32.TryParse(parts[1], out minor) || !Int32.TryParse(parts[2], out patch) || major < 0 || major > 65534 || minor < 0 || minor > 9 || patch < 0 || patch > 9 || version != major + "." + minor + "." + patch) throw new InvalidDataException("版本号无效。");
            return major * 100 + minor * 10 + patch;
        }
        internal static XElement ReadXml(string text) {
            if (text.Length > 32768) throw new InvalidDataException("更新配置过大。");
            text = text.TrimStart('\uFEFF');
            using (var input = new StringReader(text))
            using (var reader = XmlReader.Create(input, new XmlReaderSettings { DtdProcessing = DtdProcessing.Prohibit, XmlResolver = null, MaxCharactersInDocument = 32768 })) return XElement.Load(reader);
        }
        internal static Release Parse(string text, string publicKey) {
            var xml = ReadXml(text);
            var release = new Release { Version = (string)xml.Attribute("version"), Url = (string)xml.Attribute("url"), Hash = (string)xml.Attribute("sha256"), Signature = (string)xml.Attribute("signature") };
            if (xml.Name != "lan_release" || (string)xml.Attribute("product") != "LanTrans" || !Int64.TryParse((string)xml.Attribute("length"), out release.Length) || release.Length <= 0 || release.Length > 50 * 1024 * 1024) throw new InvalidDataException("更新配置无效。");
            VersionNumber(release.Version);
            Uri address;
            if (!Uri.TryCreate(release.Url, UriKind.Absolute, out address) || release.Url != Origin + "/lan_trans/updates/releases/lan_LanTrans-" + release.Version + ".exe" || address.Scheme != "https") throw new InvalidDataException("更新下载地址不受信任。");
            if (release.Hash == null || release.Hash.Length != 64 || release.Hash.Any(character => !"0123456789abcdef".Contains(character))) throw new InvalidDataException("更新摘要无效。");
            using (var rsa = new RSACryptoServiceProvider()) {
                rsa.PersistKeyInCsp = false; rsa.FromXmlString(publicKey);
                if (!rsa.VerifyData(Encoding.UTF8.GetBytes(release.SigningText), CryptoConfig.MapNameToOID("SHA256"), Convert.FromBase64String(release.Signature ?? ""))) throw new InvalidDataException("更新签名校验失败。");
            }
            return release;
        }
        internal XElement Xml() { return new XElement("lan_release", new XAttribute("product", "LanTrans"), new XAttribute("version", Version), new XAttribute("url", Url), new XAttribute("length", Length), new XAttribute("sha256", Hash), new XAttribute("signature", Signature)); }
        internal static string Digest(string path) { using (var hash = SHA256.Create()) using (var file = File.OpenRead(path)) return BitConverter.ToString(hash.ComputeHash(file)).Replace("-", "").ToLowerInvariant(); }
        internal void VerifyFile(string path) {
            if (!File.Exists(path) || new FileInfo(path).Length != Length || Digest(path) != Hash) throw new InvalidDataException("更新文件不完整或已被修改。");
            if (FileVersionInfo.GetVersionInfo(path).ProductVersion != Version) throw new InvalidDataException("更新文件版本不一致。");
        }
        internal static string PublicKey() { using (var source = Assembly.GetExecutingAssembly().GetManifestResourceStream("LanTrans.UpdatePublicKey.xml")) using (var reader = new StreamReader(source)) return reader.ReadToEnd(); }
        internal static string InstallRoot { get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "Programs", "LanTrans"); } }
        internal static string UpdateRoot { get { return Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "LanTrans", "updates"); } }
        internal static bool Inside(string path, string directory) { return Path.GetFullPath(path).StartsWith(Path.GetFullPath(directory).TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar, StringComparison.OrdinalIgnoreCase); }
        internal static void AtomicXml(string path, XElement xml) {
            string temporary = path + "." + Guid.NewGuid().ToString("N") + ".tmp";
            xml.Save(temporary);
            if (File.Exists(path)) File.Replace(temporary, path, null); else File.Move(temporary, path);
        }
        internal static HttpWebRequest Request(string url, int timeout) {
            ServicePointManager.SecurityProtocol |= SecurityProtocolType.Tls12;
            var request = (HttpWebRequest)WebRequest.Create(url);
            request.Timeout = timeout; request.ReadWriteTimeout = timeout; request.AllowAutoRedirect = false;
            request.CachePolicy = new System.Net.Cache.RequestCachePolicy(System.Net.Cache.RequestCacheLevel.NoCacheNoStore);
            request.UserAgent = "LanTrans-Updater/1";
            return request;
        }
        internal static Release Fetch(string publicKey) {
            using (var response = Request(Feed + "?check=" + DateTime.UtcNow.Ticks, 15000).GetResponse())
            using (var stream = response.GetResponseStream()) {
                var buffer = new byte[32769]; int length = 0, read;
                while (length < buffer.Length && (read = stream.Read(buffer, length, buffer.Length - length)) > 0) length += read;
                if (length == buffer.Length) throw new InvalidDataException("更新配置过大。");
                return Parse(Encoding.UTF8.GetString(buffer, 0, length), publicKey);
            }
        }
        internal string Download(string directory) {
            Directory.CreateDirectory(directory);
            string path = Path.Combine(directory, "payload.exe");
            try {
                using (var response = Request(Url, 120000).GetResponse())
                using (var input = response.GetResponseStream())
                using (var output = new FileStream(path, FileMode.CreateNew, FileAccess.Write, FileShare.None)) {
                    var buffer = new byte[65536]; long total = 0; int read;
                    while ((read = input.Read(buffer, 0, buffer.Length)) > 0) { total += read; if (total > Length) throw new InvalidDataException("下载文件超出声明大小。"); output.Write(buffer, 0, read); }
                }
                VerifyFile(path); Xml().Save(Path.Combine(directory, "release.xml")); return path;
            } catch { if (File.Exists(path)) File.Delete(path); throw; }
        }
    }
}
