using System;
using System.Collections;
using System.ComponentModel;
using System.Diagnostics;
using System.Globalization;
using System.IO;
using System.Reflection;
using System.Runtime.InteropServices;
using System.Security.Principal;
using System.Threading.Tasks;

namespace LanTrans {
    internal static class LanNetwork {
        private static object Get(object target, string name) { return target.GetType().InvokeMember(name, BindingFlags.GetProperty, null, target, null); }
        private static void Set(object target, string name, object value) { target.GetType().InvokeMember(name, BindingFlags.SetProperty, null, target, new[] { value }); }
        private static object Call(object target, string name, params object[] values) { return target.GetType().InvokeMember(name, BindingFlags.InvokeMethod, null, target, values); }
        internal static string RuleName(int port, int protocol) { ValidatePort(port); return "LanTrans LAN " + (protocol == 6 ? "TCP " : "UDP ") + port.ToString(CultureInfo.InvariantCulture); }
        private static void ValidatePort(int port) { if (port < 1 || port > 65535) throw new ArgumentOutOfRangeException("port"); }
        internal static void Repair(int port) {
            ValidatePort(port);
            using (var identity = WindowsIdentity.GetCurrent()) if (!new WindowsPrincipal(identity).IsInRole(WindowsBuiltInRole.Administrator)) throw new UnauthorizedAccessException("修复局域网连接需要 Windows 管理员权限。");
            object policy = Activator.CreateInstance(Type.GetTypeFromProgID("HNetCfg.FwPolicy2", true)), rules = null;
            try {
                rules = Get(policy, "Rules");
                foreach (int protocol in new[] { 6, 17 }) {
                    object rule = Activator.CreateInstance(Type.GetTypeFromProgID("HNetCfg.FWRule", true));
                    try {
                        Set(rule, "Name", RuleName(port, protocol)); Set(rule, "Grouping", "LanTrans");
                        Set(rule, "Description", "LanTrans 局域网消息和文件，仅允许本地子网访问固定端口；更新版本后继续生效。");
                        Set(rule, "Protocol", protocol); Set(rule, "LocalPorts", port.ToString(CultureInfo.InvariantCulture));
                        Set(rule, "RemoteAddresses", "LocalSubnet"); Set(rule, "Profiles", 7);
                        Set(rule, "Direction", 1); Set(rule, "Action", 1); Set(rule, "Enabled", true); Set(rule, "EdgeTraversal", false);
                        // Replace only rules owned by this feature, never user/admin block rules.
                        Call(rules, "Remove", RuleName(port, protocol)); Call(rules, "Add", rule);
                    } finally { Marshal.FinalReleaseComObject(rule); }
                }
                string executable = Process.GetCurrentProcess().MainModule.FileName;
                foreach (object rule in (IEnumerable)rules) try {
                    string application = (string)Get(rule, "ApplicationName");
                    int protocol = (int)Get(rule, "Protocol");
                    if ((bool)Get(rule, "Enabled") && (int)Get(rule, "Direction") == 1 && (int)Get(rule, "Action") == 0 && (protocol == 6 || protocol == 17 || protocol == 256)
                        && !String.IsNullOrEmpty(application) && String.Equals(Environment.ExpandEnvironmentVariables(application), executable, StringComparison.OrdinalIgnoreCase))
                        throw new IOException("局域网规则已添加，但 Windows 防火墙另有明确阻止当前 LanTrans 的规则。请在防火墙中允许 LanTrans；已有阻止规则不会被自动删除。");
                } finally { Marshal.FinalReleaseComObject(rule); }
            } finally { if (rules != null) Marshal.FinalReleaseComObject(rules); Marshal.FinalReleaseComObject(policy); }
        }
        internal static async Task RequestRepair(int port) {
            ValidatePort(port);
            try {
                using (var helper = Process.Start(new ProcessStartInfo(Process.GetCurrentProcess().MainModule.FileName, "--repair-network " + port.ToString(CultureInfo.InvariantCulture)) { UseShellExecute = true, Verb = "runas" })) {
                    await Task.Run(() => helper.WaitForExit());
                    if (helper.ExitCode != 0) throw new InvalidOperationException("连接修复未完成；请查看系统提示或联系管理员检查防火墙策略。");
                }
            } catch (Win32Exception error) { if (error.NativeErrorCode == 1223) throw new InvalidOperationException("已取消管理员授权，局域网连接设置未修改。"); throw; }
        }
    }
}
