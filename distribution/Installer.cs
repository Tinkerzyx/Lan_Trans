using System;
using System.Diagnostics;
using System.Drawing;
using System.IO;
using System.Reflection;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;
using System.Xml.Linq;
using Microsoft.Win32;

namespace LanTrans.Distribution {
    internal static class Installer {
        private static byte[] Resource(string name) { using (var input = Assembly.GetExecutingAssembly().GetManifestResourceStream(name)) using (var output = new MemoryStream()) { input.CopyTo(output); return output.ToArray(); } }
        internal static Bitmap IconPreview() {
            // Decode the official PNG frame directly: Framework Icon.ToBitmap can misread PNG-backed ICOs.
            byte[] bytes = Resource("LanTrans.Icon.ico");
            for (int index = 0; index < BitConverter.ToUInt16(bytes, 4); index++) {
                int entry = 6 + index * 16;
                if (bytes[entry] != 64 || bytes[entry + 1] != 64) continue;
                using (var stream = new MemoryStream(bytes, BitConverter.ToInt32(bytes, entry + 12), BitConverter.ToInt32(bytes, entry + 8)))
                using (var bitmap = new Bitmap(stream)) return new Bitmap(bitmap);
            }
            throw new InvalidDataException("应用图标缺少 64 像素帧。");
        }
        internal static void Shortcut(string path, string target, string icon) {
            object shell = Activator.CreateInstance(Type.GetTypeFromProgID("WScript.Shell"));
            object link = shell.GetType().InvokeMember("CreateShortcut", BindingFlags.InvokeMethod, null, shell, new object[] { path });
            try {
                foreach (var entry in new[] { new[] { "TargetPath", target }, new[] { "WorkingDirectory", Path.GetDirectoryName(target) }, new[] { "IconLocation", icon + ",0" }, new[] { "Description", "LanTrans 局域网消息与文件" } }) link.GetType().InvokeMember(entry[0], BindingFlags.SetProperty, null, link, new object[] { entry[1] });
                link.GetType().InvokeMember("Save", BindingFlags.InvokeMethod, null, link, null);
            } finally { System.Runtime.InteropServices.Marshal.FinalReleaseComObject(link); System.Runtime.InteropServices.Marshal.FinalReleaseComObject(shell); }
        }
        internal static void InstallFiles(string root) {
            string manifest = System.Text.Encoding.UTF8.GetString(Resource("LanTrans.Release.xml"));
            var release = Release.Parse(manifest, Release.PublicKey());
            string target = Launcher.VersionPath(root, release.Version); Directory.CreateDirectory(Path.GetDirectoryName(target));
            string staging = target + ".new"; File.WriteAllBytes(staging, Resource("LanTrans.Payload.exe")); release.VerifyFile(staging);
            if (File.Exists(Path.Combine(root, "current.xml"))) {
                var current = Release.ReadXml(File.ReadAllText(Path.Combine(root, "current.xml")));
                if (Release.VersionNumber((string)current.Attribute("current")) > Release.VersionNumber(release.Version)) { File.Delete(staging); throw new IOException("已安装的版本更新，不允许降级。"); }
            }
            File.Copy(staging, target, true); File.Delete(staging);
            File.WriteAllText(Path.Combine(Path.GetDirectoryName(target), "release.xml"), manifest);
            File.WriteAllBytes(Path.Combine(root, "LanTrans.exe"), Resource("LanTrans.Launcher.exe"));
            File.WriteAllBytes(Path.Combine(root, "LanTrans.ico"), Resource("LanTrans.Icon.ico"));
            Release.AtomicXml(Path.Combine(root, "current.xml"), new XElement("installation", new XAttribute("current", release.Version)));
        }
        [STAThread]
        private static void Main() {
            Application.EnableVisualStyles();
            var form = new Form { Text = "LanTrans 安装程序", ClientSize = new Size(540, 285), FormBorderStyle = FormBorderStyle.FixedDialog, MaximizeBox = false, StartPosition = FormStartPosition.CenterScreen, Font = new Font("Microsoft YaHei UI", 10), BackColor = Color.White };
            using (var stream = new MemoryStream(Resource("LanTrans.Icon.ico")))
            using (var icon = new Icon(stream, 64, 64)) form.Icon = (Icon)icon.Clone();
            var release = Release.Parse(System.Text.Encoding.UTF8.GetString(Resource("LanTrans.Release.xml")), Release.PublicKey());
            form.Controls.Add(new PictureBox { Image = IconPreview(), SizeMode = PictureBoxSizeMode.Zoom, Bounds = new Rectangle(30, 28, 64, 64) });
            form.Controls.Add(new Label { Text = "安装 LanTrans Ver. " + release.Version, Font = new Font(form.Font.FontFamily, 16, FontStyle.Bold), AutoSize = true, Location = new Point(112, 37) });
            var status = new Label { Text = "安装到当前用户，无需管理员权限。\r\n创建快捷方式，登录时自动启动到托盘。\r\n支持自动更新与卸载，需要 .NET Framework 4.8。\r\n\r\n位置：" + Release.InstallRoot, Bounds = new Rectangle(30, 108, 480, 112) };
            form.Controls.Add(status);
            var install = new Button { Text = "安装", Bounds = new Rectangle(390, 235, 120, 34) }; form.Controls.Add(install);
            bool busy = false; form.FormClosing += (sender, args) => { if (busy) args.Cancel = true; };
            install.Click += async delegate {
                using (var framework = Registry.LocalMachine.OpenSubKey("SOFTWARE\\Microsoft\\NET Framework Setup\\NDP\\v4\\Full")) {
                    if (framework == null || Convert.ToInt32(framework.GetValue("Release", 0)) < 528040) { MessageBox.Show(form, "请先安装 .NET Framework 4.8，然后重新运行安装程序。", "LanTrans"); return; }
                }
                try {
                    using (var running = Mutex.OpenExisting("Global\\LanTrans.SingleMachine")) { MessageBox.Show(form, "请先从托盘退出当前 LanTrans，再安装。不会强制关闭或中断传输。", "LanTrans"); return; }
                } catch (WaitHandleCannotBeOpenedException) { }
                install.Enabled = false; busy = true; status.Text = "正在安装…";
                try {
                    await Task.Run(() => InstallFiles(Release.InstallRoot));
                    string target = Path.Combine(Release.InstallRoot, "LanTrans.exe"), icon = Path.Combine(Release.InstallRoot, "LanTrans.ico");
                    string start = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.Programs), "LanTrans"); Directory.CreateDirectory(start);
                    Shortcut(Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.DesktopDirectory), "LanTrans.lnk"), target, icon);
                    Shortcut(Path.Combine(start, "LanTrans.lnk"), target, icon);
                    using (var key = Registry.CurrentUser.CreateSubKey("Software\\Microsoft\\Windows\\CurrentVersion\\Uninstall\\LanTrans")) {
                        key.SetValue("DisplayName", "LanTrans"); key.SetValue("DisplayVersion", release.Version); key.SetValue("Publisher", "LanTrans"); key.SetValue("InstallLocation", Release.InstallRoot); key.SetValue("DisplayIcon", icon); key.SetValue("UninstallString", "\"" + target + "\" --uninstall"); key.SetValue("NoModify", 1); key.SetValue("NoRepair", 1);
                    }
                    StartupRegistration.Enable(target);
                    busy = false; form.Hide();
                    Process.Start(new ProcessStartInfo(target) { UseShellExecute = false }); form.Close();
                } catch (Exception error) { status.Text = "安装未完成：" + error.Message; install.Enabled = true; busy = false; }
            };
            using (var mutex = new Mutex(false, "Local\\LanTrans.InstallationUpdate")) {
                bool owned;
                try { owned = mutex.WaitOne(0); } catch (AbandonedMutexException) { owned = true; }
                if (!owned) { MessageBox.Show("已有安装或更新正在进行，请稍后再试。", "LanTrans"); return; }
                try { Application.Run(form); } finally { mutex.ReleaseMutex(); }
            }
        }
    }
}
