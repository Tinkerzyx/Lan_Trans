using System;
using System.IO;
using System.Windows.Forms;

internal static class ConfigurePhotoPrinter {
    [STAThread]
    private static int Main(string[] args) {
        try {
            if (args.Length < 2) throw new ArgumentException("Usage: ConfigurePhotoPrinter --capture|--validate <profile.xml>");
            if (args[0] == "--validate") {
                var profile = LanTrans.PhotoPrintProfile.Load(args[1]);
                byte[] mode = LanTrans.NativePhotoPrinter.Validate(profile);
                Console.WriteLine("VALIDATED printer=" + profile.Printer + " preset=A4照片 portrait=true copies=1 devmodeBytes=" + mode.Length + " driver=" + profile.Driver + " version=" + profile.DriverVersion + " exactConfiguration=" + (Convert.ToBase64String(mode) == Convert.ToBase64String(profile.Mode)));
                Console.WriteLine(LanTrans.NativePhotoPrinter.InspectDevice(profile));
                return 0;
            }
            if (args[0] != "--capture") throw new ArgumentException("Unsupported command");
            Application.EnableVisualStyles();
            using (var owner = new Form { Text = "LanTrans 打印预设配置", WindowState = FormWindowState.Maximized, StartPosition = FormStartPosition.CenterScreen }) {
                owner.Controls.Add(new Label { Text = "在驱动中选择 A4照片、纵向、1份，然后确定。\r\n这里只保存本机配置，不会提交打印。", Dock = DockStyle.Fill, Padding = new Padding(16) });
                Exception failure = null;
                owner.Shown += delegate {
                    try {
                        var profile = LanTrans.NativePhotoPrinter.Capture(owner.Handle, "L805 Series(网络)");
                        profile.Save(Path.GetFullPath(args[1])); Console.WriteLine("SAVED " + Path.GetFullPath(args[1]));
                    } catch (Exception error) { failure = error; }
                    owner.Close();
                };
                Application.Run(owner); if (failure != null) throw failure;
            }
            return 0;
        } catch (Exception error) { Console.Error.WriteLine(error.Message); return 1; }
    }
}
