using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Threading;
using System.Windows.Forms;
using System.Xml.Linq;
using Microsoft.Win32;

namespace LanTrans.Distribution {
    internal static class Launcher {
        internal static string StartupArguments(string[] args) {
            if (args.Length == 0) return "";
            if (args.Length == 1 && args[0] == "--start-hidden") return "--start-hidden";
            throw new InvalidDataException("启动参数无效。");
        }
        internal static string VersionPath(string root, string version) { Release.VersionNumber(version); return Path.Combine(root, "versions", version, "LanTrans.exe"); }
        internal static void VerifyVersion(string root, string version) {
            string executable = VersionPath(root, version);
            Release.Parse(File.ReadAllText(Path.Combine(Path.GetDirectoryName(executable), "release.xml")), Release.PublicKey()).VerifyFile(executable);
        }
        internal static Process Launch(string root, string version, string arguments) {
            VerifyVersion(root, version);
            return Process.Start(new ProcessStartInfo(VersionPath(root, version), arguments) { UseShellExecute = false, WorkingDirectory = root });
        }
        internal static XElement Recover(XElement state, Func<string, bool> healthy) {
            if (state.Attribute("pending") == null) return state;
            if (healthy((string)state.Attribute("pending"))) return new XElement("installation", new XAttribute("current", (string)state.Attribute("current")), new XAttribute("previous", (string)state.Attribute("previous")));
            string previous = (string)state.Attribute("previous"); Release.VersionNumber(previous);
            return new XElement("installation", new XAttribute("current", previous));
        }
        [STAThread]
        private static int Main(string[] args) {
            try {
                string root = Release.InstallRoot;
                string self = Process.GetCurrentProcess().MainModule.FileName;
                if (args.Length == 2 && args[0] == "--finish-uninstall") { FinishUninstall(args[1]); return 0; }
                if (!String.Equals(Path.GetFullPath(self), Path.Combine(root, "LanTrans.exe"), StringComparison.OrdinalIgnoreCase)) throw new IOException("启动器必须从安装目录运行，请重新安装 LanTrans。");
                if (args.Length == 1 && args[0] == "--uninstall") { Uninstall(root); return 0; }
                using (var mutex = new Mutex(false, "Local\\LanTrans.InstallationUpdate")) {
                    try { if (!mutex.WaitOne(60000)) throw new IOException("正在更新，请稍后重试。"); } catch (AbandonedMutexException) { }
                    try {
                        if (args.Length == 2 && args[0] == "--apply-update") { Apply(root, args[1]); return 0; }
                        string startupArguments = StartupArguments(args);
                        string statePath = Path.Combine(root, "current.xml");
                        var state = Release.ReadXml(File.ReadAllText(statePath));
                        string expectedVersion = (string)state.Attribute("current");
                        state = Recover(state, path => HealthExists(path) && (string)Release.ReadXml(File.ReadAllText(path)).Attribute("version") == expectedVersion);
                        Release.AtomicXml(statePath, state);
                        Launch(root, (string)state.Attribute("current"), startupArguments);
                    } finally { mutex.ReleaseMutex(); }
                }
                return 0;
            } catch (Exception error) {
                Directory.CreateDirectory(Release.UpdateRoot);
                File.AppendAllText(Path.Combine(Release.UpdateRoot, "launcher.log"), DateTime.UtcNow.ToString("o") + " " + error + Environment.NewLine);
                if (args.Length == 0 || args[0] != "--apply-update") MessageBox.Show("LanTrans 操作未完成：" + error.Message, "LanTrans", MessageBoxButtons.OK, MessageBoxIcon.Warning); return 1;
            }
        }
        private static bool HealthExists(string path) {
            if (!Release.Inside(path, Release.UpdateRoot) || !File.Exists(path)) return false;
            try { var xml = Release.ReadXml(File.ReadAllText(path)); return xml.Name == "healthy" && File.Exists(path); } catch { return false; }
        }
        internal static void Apply(string root, string requestPath) {
            if (!Release.Inside(requestPath, Release.UpdateRoot)) throw new IOException("更新请求位置无效。");
            string directory = Path.GetDirectoryName(Path.GetFullPath(requestPath));
            var request = Release.ReadXml(File.ReadAllText(requestPath));
            var release = Release.Parse(File.ReadAllText(Path.Combine(directory, "release.xml")), Release.PublicKey());
            string payload = Path.Combine(directory, "payload.exe"); release.VerifyFile(payload);
            string statePath = Path.Combine(root, "current.xml"); var oldState = Release.ReadXml(File.ReadAllText(statePath));
            string previous = (string)oldState.Attribute("current");
            if (Release.VersionNumber(release.Version) <= Release.VersionNumber(previous)) throw new IOException("拒绝降级或重复更新。");
            int parentId = (int)request.Attribute("pid"), port = (int)request.Attribute("port");
            if (port < 1 || port > 65535) throw new IOException("更新端口无效。");
            using (var parent = Process.GetProcessById(parentId)) {
                if (parent.StartTime.ToUniversalTime().Ticks != (long)request.Attribute("started") || !String.Equals(parent.MainModule.FileName, VersionPath(root, previous), StringComparison.OrdinalIgnoreCase)) throw new IOException("更新请求进程不匹配。");
                File.WriteAllText(Path.Combine(directory, "ready"), "ready");
                var deadline = DateTime.UtcNow.AddSeconds(60);
                while (!parent.HasExited && DateTime.UtcNow < deadline && !File.Exists(Path.Combine(directory, "cancelled"))) Thread.Sleep(100);
                if (!parent.HasExited) throw new IOException("主程序尚未安全退出，更新已取消。");
            }
            if(File.Exists(Path.Combine(directory,"cancelled"))) throw new IOException("更新已由主程序取消。");
            string health = Path.Combine(directory, "healthy.xml");
            var pending = new XElement("installation", new XAttribute("current", release.Version), new XAttribute("previous", previous), new XAttribute("pending", health));
            string visibility = (bool?)request.Attribute("hidden") == true ? " --start-hidden" : "";
            Process child = null;
            try {
                UpdatePort.WaitUntilReleased(port,TimeSpan.FromSeconds(15));
                string target = VersionPath(root, release.Version); Directory.CreateDirectory(Path.GetDirectoryName(target));
                File.Copy(payload, target, true); File.Copy(Path.Combine(directory, "release.xml"), Path.Combine(Path.GetDirectoryName(target), "release.xml"), true); release.VerifyFile(target);
                Release.AtomicXml(statePath, pending);
                child = Launch(root, release.Version, "--port " + port + " --update-health \"" + health + "\"" + visibility);
                var deadline = DateTime.UtcNow.AddSeconds(45);
                while (DateTime.UtcNow < deadline && !child.HasExited && !HealthExists(health)) Thread.Sleep(200);
                if (!HealthExists(health)) throw new IOException("新版启动检查失败，正在恢复旧版。");
                var result = Release.ReadXml(File.ReadAllText(health));
                if ((string)result.Attribute("version") != release.Version || (int)result.Attribute("pid") != child.Id) throw new IOException("新版健康检查不匹配。");
                Release.AtomicXml(statePath, Recover(pending, path => true));
            } catch {
                if (child != null && !child.HasExited) { child.Kill(); child.WaitForExit(10000); }
                Release.AtomicXml(statePath, oldState); Launch(root, previous, "--port " + port + visibility); throw;
            } finally { if (child != null) child.Dispose(); }
            try {
                if (String.Equals(Path.GetFullPath(root), Release.InstallRoot, StringComparison.OrdinalIgnoreCase))
                    using (var key = Registry.CurrentUser.OpenSubKey("Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\LanTrans", true)) if (key != null) key.SetValue("DisplayVersion", release.Version);
                File.Delete(payload);
                foreach (string versionDirectory in Directory.GetDirectories(Path.Combine(root, "versions"))) {
                    if (Path.GetFileName(versionDirectory) == release.Version || Path.GetFileName(versionDirectory) == previous || (File.GetAttributes(versionDirectory) & FileAttributes.ReparsePoint) != 0) continue;
                    File.Delete(Path.Combine(versionDirectory, "LanTrans.exe")); File.Delete(Path.Combine(versionDirectory, "release.xml"));
                    if (Directory.GetFileSystemEntries(versionDirectory).Length == 0) Directory.Delete(versionDirectory);
                }
                foreach (string name in new[] { "request.xml", "release.xml", "ready", "healthy.xml" }) File.Delete(Path.Combine(directory, name));
                if (Directory.GetFileSystemEntries(directory).Length == 0) Directory.Delete(directory);
            } catch (IOException) { } catch (UnauthorizedAccessException) { }
        }
        private static bool Running() { try { using (var mutex = Mutex.OpenExisting("Global\\LanTrans.SingleMachine")) return true; } catch (WaitHandleCannotBeOpenedException) { return false; } }
        private static void Uninstall(string root) {
            if (Running()) throw new IOException("请先从系统托盘退出 LanTrans，再卸载。不会强制中断传输。");
            if (MessageBox.Show("卸载 LanTrans？聊天记录、设置和接收文件将保留。", "LanTrans", MessageBoxButtons.OKCancel, MessageBoxIcon.Question) != DialogResult.OK) return;
            string helper = Path.Combine(Path.GetTempPath(), "LanTrans-uninstall-" + Guid.NewGuid().ToString("N") + ".exe");
            File.Copy(Path.Combine(root, "LanTrans.exe"), helper);
            Process.Start(new ProcessStartInfo(helper, "--finish-uninstall " + Process.GetCurrentProcess().Id) { UseShellExecute = false, CreateNoWindow = true });
        }
        private static void FinishUninstall(string parentId) {
            string self = Process.GetCurrentProcess().MainModule.FileName;
            if (!Release.Inside(self, Path.GetTempPath()) || !Path.GetFileName(self).StartsWith("LanTrans-uninstall-", StringComparison.Ordinal) || Release.Digest(self) != Release.Digest(Path.Combine(Release.InstallRoot, "LanTrans.exe"))) throw new IOException("卸载助手来源无效。");
            try { using (var parent = Process.GetProcessById(Int32.Parse(parentId))) {
                if (!String.Equals(parent.MainModule.FileName, Path.Combine(Release.InstallRoot, "LanTrans.exe"), StringComparison.OrdinalIgnoreCase)) throw new IOException("卸载来源无效。");
                if (!parent.WaitForExit(15000)) throw new IOException("卸载启动器尚未退出。");
            } } catch (ArgumentException) { }
            if (Running()) throw new IOException("LanTrans 仍在运行。");
            StartupRegistration.Remove(Path.Combine(Release.InstallRoot, "LanTrans.exe"));
            foreach (string path in new[] { Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory), "LanTrans.lnk"), Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Programs), "LanTrans", "LanTrans.lnk") }) if (File.Exists(path)) File.Delete(path);
            Registry.CurrentUser.DeleteSubKeyTree("Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\LanTrans", false);
            DeleteInstallation(Release.InstallRoot);
        }
        private static void DeleteInstallation(string directory) {
            if (!String.Equals(Path.GetFullPath(directory), Release.InstallRoot, StringComparison.OrdinalIgnoreCase) && !Release.Inside(directory, Release.InstallRoot)) throw new IOException("拒绝删除安装目录以外的位置。");
            if ((File.GetAttributes(directory) & FileAttributes.ReparsePoint) != 0) throw new IOException("拒绝跟随安装目录中的链接。");
            foreach (string path in Directory.GetDirectories(directory)) DeleteInstallation(path);
            foreach (string path in Directory.GetFiles(directory)) File.Delete(path);
            Directory.Delete(directory);
        }
    }
}
