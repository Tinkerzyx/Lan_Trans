using System;
using System.IO;
using Microsoft.Win32;

namespace LanTrans.Distribution {
    internal static class StartupRegistration {
        internal const string RunKey = @"Software\Microsoft\Windows\CurrentVersion\Run";
        internal const string ValueName = "LanTrans";
        internal static string Command(string target) {
            if (String.IsNullOrEmpty(target) || target.IndexOf('"') >= 0) throw new ArgumentException("自启动程序路径无效。");
            return "\"" + Path.GetFullPath(target) + "\" --start-hidden";
        }
        internal static void Enable(RegistryKey key, string target) { key.SetValue(ValueName, Command(target), RegistryValueKind.String); }
        internal static void Remove(RegistryKey key, string target) {
            if (key != null && String.Equals(key.GetValue(ValueName) as string, Command(target), StringComparison.OrdinalIgnoreCase)) key.DeleteValue(ValueName, false);
        }
        internal static void Enable(string target) { using (var key = Registry.CurrentUser.CreateSubKey(RunKey)) Enable(key, target); }
        internal static void Remove(string target) { using (var key = Registry.CurrentUser.OpenSubKey(RunKey, true)) Remove(key, target); }
    }
}
