using System;
using System.IO;
using System.Xml.Linq;

namespace LanTrans {
    internal sealed class Preferences {
        public string DisplayName = Environment.UserName;
        public bool CloseToTray = true;
        public bool MessageNotifications = true;
        public int NotificationMode = 0;
        public bool TransferNotifications = true;
        public bool ShowPreview;
        public bool PlaySound;
        public bool AskDirectory = true;
        public bool PrintEnabled;
        public string ReceiveDirectory = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.MyDocuments), "LanTrans Downloads");

        public static Preferences Load(string path) {
            var settings = new Preferences();
            if (!File.Exists(path)) return settings;
            var source = XElement.Load(path);
            settings.DisplayName = (string)source.Element("displayName") ?? settings.DisplayName;
            settings.CloseToTray = (bool?)source.Element("closeToTray") ?? true;
            settings.MessageNotifications = (bool?)source.Element("messageNotifications") ?? true;
            settings.NotificationMode = Math.Max(0, Math.Min(2, (int?)source.Element("notificationMode") ?? 0));
            settings.TransferNotifications = (bool?)source.Element("transferNotifications") ?? true;
            settings.ShowPreview = (bool?)source.Element("showPreview") ?? false;
            settings.PlaySound = (bool?)source.Element("playSound") ?? false;
            settings.AskDirectory = (bool?)source.Element("askDirectory") ?? true;
            settings.PrintEnabled = (bool?)source.Element("printEnabled") ?? false;
            settings.ReceiveDirectory = (string)source.Element("receiveDirectory") ?? settings.ReceiveDirectory;
            return settings;
        }
        public void Save(string path) {
            Directory.CreateDirectory(Path.GetDirectoryName(path));
            var source = new XElement("lantrans-settings", new XAttribute("version", 1),
                new XElement("displayName", DisplayName), new XElement("closeToTray", CloseToTray),
                new XElement("messageNotifications", MessageNotifications), new XElement("notificationMode", NotificationMode),
                new XElement("transferNotifications", TransferNotifications), new XElement("showPreview", ShowPreview),
                new XElement("playSound", PlaySound), new XElement("askDirectory", AskDirectory), new XElement("receiveDirectory", ReceiveDirectory), new XElement("printEnabled", PrintEnabled));
            source.Save(path + ".tmp");
            if (File.Exists(path)) File.Replace(path + ".tmp", path, null); else File.Move(path + ".tmp", path);
        }
        public bool ShouldNotify(bool transfer, bool viewingConversation) {
            return transfer ? TransferNotifications : MessageNotifications;
        }
    }
}
