using System;
using System.Collections.Generic;
using System.Collections.ObjectModel;
using System.ComponentModel;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Markup;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using System.Xml.Linq;
using Forms = System.Windows.Forms;
using LanTrans.Distribution;

namespace LanTrans {
    internal sealed class CompactAttachmentRow : Grid {
        protected override Size MeasureOverride(Size availableSize) {
            double width = 0;
            foreach (UIElement child in Children) { child.Measure(new Size(Double.PositiveInfinity, Double.PositiveInfinity)); width += child.DesiredSize.Width; }
            return base.MeasureOverride(new Size(Math.Min(availableSize.Width, width), availableSize.Height));
        }
    }
    internal sealed class Contact {
        public string Id { get; set; }
        public string Name { get; set; }
        public string Address { get; set; }
        public string Machine { get; set; }
        public string Group { get; set; }
        public bool Online { get; set; }
        public bool Away { get; set; }
        public bool Encryption { get; set; }
        public bool PrintProtocol { get; set; }
        public bool PrintImages { get; set; }
        public string PrintBadge { get { return Online && PrintImages ? "⎙" : ""; } }
        public ImageSource PrintIcon { get { return RuntimeAssets.PrintIcon(); } }
        public string Initial { get { return String.IsNullOrEmpty(Name) ? "?" : Name.Substring(0, 1); } }
        public string Subtitle { get { return (Online ? (Away ? "暂时离开" : "在线") : "离线") + " · " + (String.IsNullOrEmpty(Group) ? Address : Group); } }
        public string Details { get { return "设备：" + Machine + "\n地址：" + Address + "\n设备标识：" + Id + (Online && PrintImages ? "\n可接收图片打印（高质量 / 标准）" : ""); } }
        public Brush AvatarColor { get { return Paint(Online ? "#D8EAE1" : "#E5E9EC"); } }
        public Brush StatusColor { get { return Paint(Online ? (Away ? "#E2AC50" : "#48A581") : "#BCC6CC"); } }
        internal static Brush Paint(string value) { return (Brush)new BrushConverter().ConvertFromString(value); }
        internal static bool IsDeviceId(string value) { return value != null && value.Length == 71 && value.StartsWith("device-", StringComparison.Ordinal) && value.Substring(7).All(character => (character >= '0' && character <= '9') || (character >= 'a' && character <= 'f')); }
    }

    internal sealed partial class Shell {
        private readonly Window window;
        private readonly NativeEngine core;
        private readonly int port;
        private readonly bool preview;
        private readonly string renderPath;
        private readonly string storage;
        private readonly string settingsPath;
        private Preferences preferences = new Preferences();
        private readonly HashSet<string> hiddenMessages = new HashSet<string>();
        private readonly HashSet<string> unreadPeers = new HashSet<string>();
        private readonly Dictionary<string, Contact> contacts = new Dictionary<string, Contact>();
        private readonly Dictionary<string, XElement> history = new Dictionary<string, XElement>();
        private readonly Dictionary<string, string> drafts = new Dictionary<string, string>();
        private readonly List<string> attachments = new List<string>();
        private readonly HashSet<string> fileOnlyAttachments = new HashSet<string>();
        private readonly DispatcherTimer timer = new DispatcherTimer();
        private Forms.NotifyIcon tray;
        private System.Drawing.Icon trayIcon;
        private bool polling, quitting, firstState = true;
        private bool historyDirty;
        private bool composingText;
        private string selectedId, contactSignature = "", messageSignature = null, nickname = "", notificationPeer, localDeviceId = "";
        private readonly TransferJournal fileJournal;
        private bool localVisible = true, changingVisibility, syncingVisibility;
        private DateTime lastSaved = DateTime.MinValue;
        private Contact Selected { get { Contact contact; return selectedId != null && contacts.TryGetValue(selectedId, out contact) ? contact : null; } }

        public Shell(int port, bool preview, string renderPath, string startupNotice = null) {
            this.port = port; this.preview = preview; this.renderPath = renderPath;
            fileJournal = new TransferJournal(preview ? null : Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "LanTrans", port.ToString(), "Diagnostics"));
            core = new NativeEngine();
            storage = Path.Combine(Environment.GetFolderPath(Environment.SpecialFolder.LocalApplicationData), "LanTrans", port.ToString(), "history.xml");
            settingsPath = Path.Combine(Path.GetDirectoryName(storage), "settings.xml");
            images = new ImageStore(Path.Combine(Path.GetDirectoryName(storage), "images"));
            using (var source = typeof(Shell).Assembly.GetManifestResourceStream("LanTrans.MainWindow.xaml")) window = (Window)XamlReader.Load(source);
            Application.Current.Resources[typeof(System.Windows.Controls.Primitives.ScrollBar)] = window.Resources["LightweightScrollBar"];
            Application.Current.Resources[typeof(Button)] = window.Resources[typeof(Button)];
            window.Title = ProductVersion.Title;
            window.Icon = RuntimeAssets.WindowIcon();
            Application.Current.MainWindow = window;
            if (Program.HealthFile != null) window.IsEnabled = false;
            Wire();
            if (!preview) {
                try { preferences = Preferences.Load(settingsPath); }
                catch { Notice("设置文件无法读取，已使用默认设置；保存设置后可修复。"); }
            }
            if (!String.IsNullOrEmpty(startupNotice)) Notice(startupNotice);
            if (!preview) InitializePrinting();
            if (!preview) { LoadHistory(); CreateTray(); }
            window.Loaded += async delegate {
                if (preview) SeedPreview();
                else { await Connect(); timer.Start(); }
                if (renderPath != null) {
                    await window.Dispatcher.InvokeAsync(new Action(() => Render(renderPath)), DispatcherPriority.ApplicationIdle);
                }
            };
            if (Program.StartHidden) { window.ShowActivated = false; window.ShowInTaskbar = false; window.Opacity = 0; }
            window.Show();
            if (Program.StartHidden) { window.Hide(); window.Opacity = 1; window.ShowInTaskbar = true; window.ShowActivated = true; }
        }
        private T Find<T>(string name) where T : class { return window.FindName(name) as T; }
        private void Text(string name, string value) { Find<TextBlock>(name).Text = value; }
        private void Wire() {
            Find<Button>("SendButton").Click += async delegate { await Send(); };
            Find<Button>("RefreshButton").Content = new Image { Source = RuntimeAssets.RefreshIcon(), Width = 18, Height = 18 };
            Find<Button>("AddPeerButton").Content = new Image { Source = RuntimeAssets.AddContactIcon(), Width = 18, Height = 18 };
            Find<Button>("SettingsButton").Content = new Image { Source = RuntimeAssets.SettingsIcon(), Width = 20, Height = 20 };
            Find<Button>("FileButton").Content = new Image { Source = RuntimeAssets.AddFileIcon(), Width = 18, Height = 18 };
            Find<Button>("ImageButton").Content = new Image { Source = RuntimeAssets.AddImageIcon(), Width = 18, Height = 18 };
            Find<Button>("RefreshButton").Click += async delegate { if (await RunOperation(() => core.Refresh())) Notice(localVisible ? "已发送发现请求；对方需在同一局域网内运行 LanTrans。" : "隐身中仍可接收联系人公告；切回在线后可主动发现。"); };
            Find<Button>("AddPeerButton").Click += delegate { AddPeer(); };
            Find<Button>("SettingsButton").Click += delegate { Settings(); };
            Find<ComboBox>("VisibilitySelector").SelectionChanged += async delegate {
                if (!syncingVisibility) await SetVisibility(Find<ComboBox>("VisibilitySelector").SelectedIndex == 0);
            };
            Find<Button>("FileButton").Click += delegate {
                var chooser = new Microsoft.Win32.OpenFileDialog { Multiselect = true, Title = "选择要发送的文件" };
                if (chooser.ShowDialog(window) == true) AddFileAttachments(chooser.FileNames);
            };
            Find<Button>("ImageButton").Click += delegate {
                var chooser = new Microsoft.Win32.OpenFileDialog { Multiselect = true, Title = "选择要发送的图片", Filter = "图片|*.png;*.jpg;*.jpeg;*.gif;*.bmp" };
                if (chooser.ShowDialog(window) == true) AddAttachments(chooser.FileNames);
            };
            Find<Button>("FolderButton").Content = new Image { Source = RuntimeAssets.AddFolderIcon(), Width = 18, Height = 18 }; Find<Button>("FolderButton").Click += delegate {
                using (var chooser = new Forms.FolderBrowserDialog { Description = "选择要发送的文件夹（包含子目录）" }) {
                    if (chooser.ShowDialog(new RuntimeAssets.DialogOwner(window)) == Forms.DialogResult.OK) AddAttachments(new[] { chooser.SelectedPath });
                }
            };
            Find<Button>("ClearAttachmentsButton").Click += delegate { attachments.Clear(); fileOnlyAttachments.Clear(); UpdateAttachments(); };
            Find<TextBox>("SearchBox").TextChanged += delegate { UpdateContacts(true); };
            Find<ListBox>("ContactList").SelectionChanged += delegate {
                var contact = Find<ListBox>("ContactList").SelectedItem as Contact;
                if (contact == null || contact.Id == selectedId) return;
                if (selectedId != null) drafts[selectedId] = Find<TextBox>("MessageInput").Text;
                selectedId = contact.Id;
                unreadPeers.Remove(selectedId); UpdateTray();
                string draft;
                Find<TextBox>("MessageInput").Text = drafts.TryGetValue(selectedId, out draft) ? draft : "";
                attachments.Clear(); fileOnlyAttachments.Clear(); UpdateAttachments(); messageSignature = "";
                UpdateConversation();
            };
            var messageInput = Find<TextBox>("MessageInput");
            TextCompositionManager.AddPreviewTextInputStartHandler(messageInput, (sender, args) => { composingText = true; });
            TextCompositionManager.AddPreviewTextInputHandler(messageInput, (sender, args) => { composingText = false; });
            messageInput.LostKeyboardFocus += delegate { composingText = false; };
            messageInput.PreviewKeyDown += async (sender, args) => {
                if (args.Key == Key.Enter && !composingText) {
                    args.Handled = true;
                    await HandleComposerEnter(Keyboard.Modifiers, args.IsRepeat);
                    return;
                }
                if (args.Key == Key.V && Keyboard.Modifiers == ModifierKeys.Control && Selected != null) {
                    try { if (Clipboard.ContainsImage()) { args.Handled = true; AddAttachments(new[] { images.Paste(Clipboard.GetImage()) }); } }
                    catch (Exception error) { Notice("无法粘贴图片：" + error.Message); }
                }
            };
            window.AllowDrop = true;
            window.PreviewDragOver += (sender, args) => { args.Effects = args.Data.GetDataPresent(DataFormats.FileDrop) ? DragDropEffects.Copy : DragDropEffects.None; args.Handled = true; };
            window.Drop += (sender, args) => {
                if (args.Data.GetDataPresent(DataFormats.FileDrop)) AddAttachments((string[])args.Data.GetData(DataFormats.FileDrop));
            };
            window.Closing += async (sender, args) => {
                if (quitting || preview) return;
                args.Cancel = true;
                if (preferences.CloseToTray) { window.Hide(); SaveHistory(); }
                else await Quit();
            };
            window.Activated += delegate { if (selectedId != null) unreadPeers.Remove(selectedId); UpdateTray(); };
            window.Closed += delegate { timer.Stop(); if (tray != null) tray.Dispose(); if (trayIcon != null) trayIcon.Dispose(); if (preview) Application.Current.Shutdown(); };
            Application.Current.Exit += delegate { core.Dispose(); };
            timer.Interval = TimeSpan.FromMilliseconds(900);
            timer.Tick += async delegate { await Poll(); };
        }
        private void CreateTray() {
            trayIcon = RuntimeAssets.TrayIcon();
            tray = new Forms.NotifyIcon { Text = "LanTrans · 局域网消息与文件", Icon = trayIcon, Visible = true };
            tray.DoubleClick += delegate { Restore(); };
            tray.BalloonTipClicked += delegate { ShowConversation(notificationPeer); };
            var menu = new Forms.ContextMenuStrip();
            menu.Items.Add("打开 LanTrans", null, delegate { Restore(); });
            menu.Items.Add("退出（停止收发和传输）", null, async delegate { await Quit(); });
            tray.ContextMenuStrip = menu;
        }
        private void Restore() { window.Show(); window.WindowState = WindowState.Normal; window.Activate(); }
        private void UpdateTray() {
            if (tray != null) tray.Text = unreadPeers.Count == 0 ? "LanTrans · 局域网消息与文件" : "LanTrans · " + unreadPeers.Count + " 个会话有未读消息";
        }
        private void ShowConversation(string peer) {
            Restore();
            Contact contact;
            if (peer != null && contacts.TryGetValue(peer, out contact)) {
                Find<TextBox>("SearchBox").Clear(); UpdateContacts(true);
                Find<ListBox>("ContactList").SelectedItem = contact;
                Find<ListBox>("ContactList").ScrollIntoView(contact);
                unreadPeers.Remove(peer); UpdateTray();
            }
        }
        private void NotifyPeer(string peer, string name, string body, bool transfer) {
            bool viewing = window.IsActive && window.IsVisible && selectedId == peer;
            if (!transfer && !viewing) { unreadPeers.Add(peer); UpdateTray(); }
            if (!preferences.ShouldNotify(transfer, viewing)) return;
            if (preferences.PlaySound) System.Media.SystemSounds.Asterisk.Play();
            if ((!transfer || preferences.NotificationMode != 1) && tray != null) {
                notificationPeer = peer;
                tray.ShowBalloonTip(3500, name, body, Forms.ToolTipIcon.None);
            }
            if (preferences.NotificationMode != 0) ShowConversation(peer);
        }
        private async Task Connect() {
            try {
                await core.Start(port);
                await core.SetProfile(preferences.DisplayName);
                await PublishPrintCapability();
                ApplyState(await core.Snapshot());
                MarkUpdateHealthy();
                StartUpdates();
            }
            catch (Exception error) {
                Notice("内置通信引擎启动失败：" + error.Message);
                Text("ConnectionLabel", "● 引擎未启动");
            }
        }
        private async Task Poll() {
            if (polling || quitting || preview || !core.IsRunning) return;
            polling = true;
            try { var state = await core.Snapshot(); ApplyState(state); await ProcessImages(); await PrintTick(state); }
            catch { Text("ConnectionLabel", "● 核心连接已断开"); }
            finally { polling = false; }
        }
        private static string Attribute(XElement node, string key) { return (string)node.Attribute(key) ?? ""; }
        private void ApplyState(XElement state) {
            fileJournal.Observe(state);
            if (!changingVisibility) localVisible = Attribute(state, "visible") != "0";
            nickname = Attribute(state, "nick");
            localDeviceId = Attribute(state, "deviceId");
            if (!String.IsNullOrEmpty(localDeviceId)) {
                contacts.Remove(localDeviceId);
                Find<TextBlock>("LocalLabel").ToolTip = "本机设备标识：" + localDeviceId + "\n设备标识不随 IP、显示名称或端口变化。";
            }
            var notifications = new List<Action>();
            foreach (var contact in contacts.Values) contact.Online = false;
            foreach (var node in state.Element("hosts").Elements("host")) {
                if (Attribute(node, "id") == localDeviceId) continue;
                if (!String.IsNullOrEmpty(localDeviceId) && !Contact.IsDeviceId(Attribute(node, "id"))) continue;
                var contact = new Contact { Id = Attribute(node, "id"), Name = Attribute(node, "name"), Address = Attribute(node, "address"), Machine = Attribute(node, "machine"), Group = Attribute(node, "group"), Online = Attribute(node, "online") == "1", Away = Attribute(node, "away") == "1", Encryption = Attribute(node, "encryption") == "1", PrintProtocol = Attribute(node, "printProtocol") == "1", PrintImages = Attribute(node, "printImages") == "1" };
                contacts[contact.Id] = contact;
            }
            foreach (var node in state.Element("messages").Elements("message")) {
                if (Attribute(node, "kind") == "control" || Attribute(node, "kind") == "repair") continue;
                if (!String.IsNullOrEmpty(localDeviceId) && !Contact.IsDeviceId(Attribute(node, "peer"))) continue;
                string id = Attribute(node, "id");
                if (hiddenMessages.Contains(id)) continue;
                XElement previous;
                bool existed = history.TryGetValue(id, out previous);
                var updated = new XElement(node);
                if (existed) foreach (string key in new[] { "imagePath", "imageState", "imageError", "imageStarted" }) {
                    if (previous.Attribute(key) != null) updated.SetAttributeValue(key, Attribute(previous, key));
                }
                string cached;
                if (pendingImages.TryGetValue(id, out cached)) {
                    updated.SetAttributeValue("imagePath", cached); updated.SetAttributeValue("imageState", "ready"); pendingImages.Remove(id);
                }
                if (existed) AttachmentState.MergeFiles(previous, updated);
                if (!existed || previous.ToString(SaveOptions.DisableFormatting) != updated.ToString(SaveOptions.DisableFormatting)) { history[id] = updated; historyDirty = true; }
                string peer = Attribute(node, "peer");
                if (!contacts.ContainsKey(peer)) contacts[peer] = new Contact { Id = peer, Name = Attribute(node, "name"), Address = "", Group = "", Machine = "" };
                if (!existed && !firstState && Attribute(node, "direction") == "in") {
                    string description = Attribute(node, "kind") == "image" ? "收到图片" : String.IsNullOrEmpty((string)node.Element("files")) ? "收到新消息" : "收到新消息和附件";
                    string body = (string)node.Element("body") ?? "";
                    if (preferences.ShowPreview && body.Length > 0) description = body.Substring(0, Math.Min(80, body.Length)).Replace('\r', ' ').Replace('\n', ' ');
                    string senderName = Attribute(node, "name");
                    notifications.Add(() => NotifyPeer(peer, senderName, description, false));
                }
                string transfer = Attribute(node, "transfer");
                if (existed && !firstState && transfer != Attribute(previous, "transfer") && (transfer == "complete" || transfer == "error")) {
                    string senderName = Attribute(node, "name");
                    notifications.Add(() => NotifyPeer(peer, senderName, transfer == "complete" ? "文件传输完成" : "文件传输失败或已取消", true));
                }
            }
            UpdateVisibility();
            Text("LocalLabel", "端口 " + port + " · " + (String.IsNullOrEmpty(nickname) ? Environment.UserName : nickname));
            Text("PeerCount", contacts.Values.Count(value => value.Online) + " 台设备在线 · " + contacts.Count + " 位联系人");
            UpdateContacts(false); UpdateConversation();
            foreach (var notification in notifications) notification();
            if (historyDirty && (DateTime.UtcNow - lastSaved).TotalSeconds > 2) SaveHistory();
            firstState = false;
        }
        private void UpdateVisibility() {
            syncingVisibility = true;
            try {
                var selector = Find<ComboBox>("VisibilitySelector");
                if (!changingVisibility) selector.SelectedIndex = localVisible ? 0 : 1;
                selector.IsEnabled = !changingVisibility && !quitting && (preview || core.IsRunning);
                if (preview) Text("ConnectionLabel", localVisible ? "● 界面预览（在线）" : "● 界面预览（隐身）");
                else if (core.IsRunning) Text("ConnectionLabel", localVisible ? "● 局域网已就绪" : "● 隐身中 · 局域网就绪");
            } finally { syncingVisibility = false; }
        }
        private async Task SetVisibility(bool value) {
            if (changingVisibility || quitting || (!preview && !core.IsRunning)) { UpdateVisibility(); return; }
            if (value == localVisible) return;
            changingVisibility = true;
            Find<ComboBox>("VisibilitySelector").IsEnabled = false;
            try {
                if (!preview) {
                    var result = await core.SetVisible(value);
                    localVisible = (string)result.Attribute("visible") == "1";
                } else localVisible = value;
                fileJournal.Record("action",new Dictionary<string,ulong>{{"operation",5},{"direction",2},{"result",localVisible?1u:0u}});
            } catch (Exception error) { Notice("在线状态未能切换：" + error.Message); }
            finally { changingVisibility = false; UpdateVisibility(); }
        }
        private void UpdateContacts(bool force) {
            string filter = Find<TextBox>("SearchBox").Text.Trim();
            var visible = contacts.Values.Where(contact => String.IsNullOrEmpty(filter) || (contact.Name + " " + contact.Group + " " + contact.Address + " " + contact.Machine).IndexOf(filter, StringComparison.CurrentCultureIgnoreCase) >= 0).OrderByDescending(contact => contact.Online).ThenBy(contact => contact.Name).ToList();
            string signature = String.Join("|", visible.Select(value => value.Id + value.Name + value.Subtitle + value.Machine + value.Encryption + value.PrintImages));
            if (!force && signature == contactSignature) return;
            contactSignature = signature;
            var list = Find<ListBox>("ContactList");
            list.ItemsSource = visible;
            list.SelectedItem = visible.FirstOrDefault(value => value.Id == selectedId);
        }
        private string Delivery(XElement node) {
            switch (Attribute(node, "delivery")) {
            case "delivered": return "已送达";
            case "queued": return "等待对方上线";
            case "negotiating": return "正在协商密钥";
            case "sending": return "正在发送 / 等待确认";
            default: return "已接收";
            }
        }
        private void UpdateConversation() {
            Contact contact = Selected;
            Find<Button>("SendButton").IsEnabled = contact != null && !preview && !sending;
            Text("ConversationTitle", contact == null ? "让沟通留在局域网里" : contact.Name);
            Find<TextBlock>("ConversationTitle").ToolTip = contact == null ? null : contact.Details;
            Text("ConversationSubtitle", contact == null ? "选择联系人开始聊天" : (contact.Online ? "在线" : "离线") + (String.IsNullOrWhiteSpace(contact.Address) ? "" : " · " + contact.Address.Trim()));
            var messages = history.Values.Where(value => contact != null && Attribute(value, "peer") == contact.Id).OrderBy(value => Int64.Parse(Attribute(value, "time"))).TakeLastCompat(300).ToList();
            string signature = selectedId + String.Concat(messages.Select(value => value.ToString(SaveOptions.DisableFormatting) + PrintSignature(value))) + (contact != null && contact.Online && contact.PrintImages);
            ConversationRenderState.Update(ref messageSignature, signature, () => {
                var panel = Find<StackPanel>("MessagePanel");
                panel.Children.Clear();
                if (messages.Count == 0) {
                    var empty = new StackPanel { Margin = new Thickness(12, 26, 12, 20), HorizontalAlignment = HorizontalAlignment.Center };
                    empty.Children.Add(new TextBlock { Text = "↗", FontSize = 38, Foreground = Contact.Paint("#91B7A7"), HorizontalAlignment = HorizontalAlignment.Center });
                    empty.Children.Add(new TextBlock { Text = contact == null ? "设备相连，消息即达" : "和 " + contact.Name + " 开始对话", FontSize = 18, FontWeight = FontWeights.SemiBold, TextWrapping = TextWrapping.Wrap, TextAlignment = TextAlignment.Center, MaxWidth = 380, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 10, 0, 8) });
                    empty.Children.Add(new TextBlock { Text = "消息与文件通过局域网直接传输\n对方离线时，消息保存在本机等待补发", FontSize = 13, TextAlignment = TextAlignment.Center, Foreground = Contact.Paint("#687C88"), LineHeight = 23 });
                    panel.Children.Add(empty);
                } else {
                    string date = "";
                    foreach (var node in messages) {
                        DateTime time = new DateTime(1970, 1, 1, 0, 0, 0, DateTimeKind.Utc).AddSeconds(Int64.Parse(Attribute(node, "time"))).ToLocalTime();
                        string nextDate = time.ToString("yyyy 年 M 月 d 日");
                        if (date != nextDate) { panel.Children.Add(new TextBlock { Text = nextDate, Foreground = Contact.Paint("#71848F"), FontSize = 11, HorizontalAlignment = HorizontalAlignment.Center, Margin = new Thickness(0, 2, 0, 14) }); date = nextDate; }
                        panel.Children.Add(Message(node, time));
                    }
                }
                Find<ScrollViewer>("MessageScroll").ScrollToEnd();
            });
        }
        private FrameworkElement Message(XElement node, DateTime time) {
            bool outgoing = Attribute(node, "direction") == "out";
            var wrapper = new StackPanel { HorizontalAlignment = outgoing ? HorizontalAlignment.Right : HorizontalAlignment.Left, MaxWidth = 480, Margin = new Thickness(outgoing ? 32 : 0, 0, outgoing ? 0 : 32, 14) };
            var content = new StackPanel();
            {
                string body = (string)node.Element("body") ?? "";
                string files = (string)node.Element("files") ?? "";
                if (!String.IsNullOrEmpty(files)) body = body.TrimEnd();
                if (!String.IsNullOrEmpty(body)) content.Children.Add(MessageText.Create(body, OpenWebLink));
                if (Attribute(node, "kind") == "image") content.Children.Add(ImageMessage(node));
                else if (!String.IsNullOrEmpty(files)) {
                    if (!String.IsNullOrEmpty(body)) content.Children.Add(new Border { Height = 1, Background = Contact.Paint(outgoing ? "#D3E5EF" : "#E5EBEF"), Margin = new Thickness(0, 14, 0, 12) });
                    string transfer = Attribute(node, "transfer");
                    var row = new CompactAttachmentRow();
                    row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                    row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
                    var names = new StackPanel();
                    string[] attachmentNames = files.Split('\n');
                    for (int index = 0; index < attachmentNames.Length; index++) {
                        string name = attachmentNames[index];
                        names.Children.Add(AttachmentLabel(Path.GetFileName(name), AttachmentIcon(AttachmentState.IconKind(node, index, name))));
                    }
                    row.Children.Add(names);
                    Button action = null;
                    if (!outgoing && transfer == "transferring") action = Button("取消接收", async delegate { await RunOperation(() => core.CancelTransfer(Attribute(node, "id"))); });
                    else if (!outgoing && transfer != "complete") action = Button("保存附件", async delegate { await Receive(node); });
                    else if (!outgoing && !String.IsNullOrEmpty(Attribute(node, "directory"))) action = Button("打开目录", delegate { OpenDirectory(Attribute(node, "directory")); });
                    if (action != null) {
                        action.Padding = new Thickness(8, 4, 8, 4); action.Margin = new Thickness(12, 0, 0, 0); action.FontSize = 12; action.VerticalAlignment = VerticalAlignment.Top;
                        Grid.SetColumn(action, 1); row.Children.Add(action);
                    }
                    content.Children.Add(row);
                    string label = transfer == "complete" ? "传输完成" : transfer == "unavailable" ? "附件会话已结束" : transfer == "error" ? "传输失败或已取消" : transfer == "transferring" ? "正在传输" : outgoing ? "等待对方接收" : "等待保存";
                    if (transfer == "error" && !String.IsNullOrEmpty(Attribute(node, "transferError"))) label = Attribute(node, "transferError");
                    long bytes;
                    long total;
                    if(Int64.TryParse(Attribute(node,"totalBytes"),out total) && total>0) {
                        Int64.TryParse(Attribute(node,"bytes"),out bytes); if(transfer=="complete")bytes=total;
                        label+=" · "+FormatBytes(bytes)+" / "+FormatBytes(total);
                        if(transfer=="transferring" || transfer=="complete") label+=" · "+Math.Min(transfer=="complete"?100:99.9,bytes*100.0/total).ToString("0.0")+"%";
                    } else if (Int64.TryParse(Attribute(node, "bytes"), out bytes) && bytes > 0) label += " · " + FormatBytes(bytes);
                    content.Children.Add(new TextBlock { Text = label, Foreground = Contact.Paint("#6D8C81"), FontSize = 11, Margin = new Thickness(0, 5, 0, 0), TextWrapping = TextWrapping.Wrap });
                }
            }
            wrapper.Children.Add(new Border { Child = content, HorizontalAlignment = outgoing ? HorizontalAlignment.Right : HorizontalAlignment.Left, Background = Contact.Paint(outgoing ? "#E7F3FA" : "#FFFFFF"), BorderBrush = Contact.Paint(outgoing ? "#D3E5EF" : "#E5EBEF"), BorderThickness = new Thickness(1), Padding = new Thickness(12, 10, 12, 10), CornerRadius = new CornerRadius(10) });
            wrapper.Children.Add(new TextBlock { Text = Delivery(node) + " · " + time.ToString("HH:mm"), Foreground = Contact.Paint("#668276"), FontSize = 11, Margin = new Thickness(3, 5, 3, 0), HorizontalAlignment = outgoing ? HorizontalAlignment.Right : HorizontalAlignment.Left });
            return wrapper;
        }
        private Button Button(string label, RoutedEventHandler action) { var button = new Button { Content = label, HorizontalAlignment = HorizontalAlignment.Left, Padding = new Thickness(12, 7, 12, 7), Margin = new Thickness(0, 6, 0, 0) }; if (action != null) button.Click += action; return button; }
        private void OpenDirectory(string path) { try { Process.Start(new ProcessStartInfo("explorer.exe", "\"" + path.Replace("\"", "") + "\"") { UseShellExecute = true }); } catch (Exception error) { Notice(error.Message); } }
        private void OpenWebLink(Uri address) {
            Uri safeAddress;
            if (!MessageText.TryWebAddress(address.AbsoluteUri, out safeAddress)) return;
            try { Process.Start(new ProcessStartInfo(safeAddress.AbsoluteUri) { UseShellExecute = true }); }
            catch (Exception error) { Notice("无法打开默认浏览器：" + error.Message); }
        }
        private static string FormatBytes(long value) { return value >= 1024 * 1024 ? (value / 1048576.0).ToString("0.0") + " MB" : (value / 1024.0).ToString("0.0") + " KB"; }
        private void AddAttachments(IEnumerable<string> paths) {
            if (Selected == null) { Notice("请先选择接收人。"); return; }
            foreach (string path in paths) if ((File.Exists(path) || Directory.Exists(path)) && !attachments.Contains(path)) attachments.Add(path);
            UpdateAttachments();
        }
        private void AddFileAttachments(IEnumerable<string> paths) {
            if (Selected == null) { Notice("请先选择接收人。"); return; }
            foreach (string path in paths) if (File.Exists(path) || Directory.Exists(path)) {
                if (!attachments.Contains(path)) attachments.Add(path);
                fileOnlyAttachments.Add(path);
            }
            UpdateAttachments();
        }
        private FrameworkElement FolderLabel(string text) {
            return AttachmentLabel(text, RuntimeAssets.FolderIcon());
        }
        private static ImageSource AttachmentIcon(string kind) {
            return kind == "folder" ? RuntimeAssets.FolderIcon() : kind == "image" ? RuntimeAssets.ImageIcon() : RuntimeAssets.FileIcon();
        }
        private FrameworkElement AttachmentLabel(string text, ImageSource iconSource) {
    var panel = new DockPanel { Margin = new Thickness(0,2,0,2) };
    var icon = new Image { Source=iconSource, Width=18, Height=18, Margin=new Thickness(0,0,7,0), VerticalAlignment=VerticalAlignment.Center }; DockPanel.SetDock(icon,Dock.Left); panel.Children.Add(icon);
    panel.Children.Add(new TextBlock { Text=text, TextWrapping=TextWrapping.Wrap, VerticalAlignment=VerticalAlignment.Center }); return panel;
}
private readonly Dictionary<string,Task<XElement>> attachmentScans = new Dictionary<string,Task<XElement>>();
private async void ShowAttachmentSize(string path, TextBlock label) {
    Task<XElement> scan; if(!attachmentScans.TryGetValue(path,out scan)) attachmentScans[path]=scan=core.InspectAttachment(path);
    try { var result=await scan; label.Text=FormatBytes((long)result.Attribute("bytes")); }
    catch(Exception error) { label.Text=error.Message; label.Foreground=Brushes.DarkRed; label.ToolTip=error.Message; }
    finally { Task<XElement> current; if(attachmentScans.TryGetValue(path,out current) && Object.ReferenceEquals(current,scan)) attachmentScans.Remove(path); }
}
private void UpdateAttachments() {
            Find<Border>("AttachmentPanel").Visibility = attachments.Count > 0 ? Visibility.Visible : Visibility.Collapsed;
            Text("AttachmentCount", "待发送附件 · " + attachments.Count + " 项");
            var items = Find<StackPanel>("AttachmentItems");
            items.Children.Clear();
            foreach (string path in attachments) {
                string attachmentPath = path;
                bool folder = Directory.Exists(path);
                var row = new Grid { Margin = new Thickness(2, 0, 2, 0), Tag = path };
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(52) });
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = new GridLength(1, GridUnitType.Star) });
                row.ColumnDefinitions.Add(new ColumnDefinition { Width = GridLength.Auto });
                bool image = !folder && !fileOnlyAttachments.Contains(path) && ImageStore.Supports(path);
                row.Children.Add(new Image { Source = AttachmentIcon(folder ? "folder" : AttachmentState.IsImageName(path) ? "image" : "file"), Width = 18, Height = 18, HorizontalAlignment = HorizontalAlignment.Left, VerticalAlignment = VerticalAlignment.Top, Margin = new Thickness(0, 10, 0, 0) });
                var details = new StackPanel { Margin = new Thickness(0, 7, 10, 7), ToolTip = path }; var sizeLabel = new TextBlock { Text="正在统计大小…", FontSize=11, Foreground=Contact.Paint("#71848F") }; ShowAttachmentSize(path,sizeLabel);
                details.Children.Add(new TextBlock { Text = Path.GetFileName(path.TrimEnd(Path.DirectorySeparatorChar, Path.AltDirectorySeparatorChar)), TextWrapping = TextWrapping.Wrap, FontSize = 14, Foreground = Contact.Paint("#29483E") });
                if (image) {
                    try { details.Children.Add(new Image { Source = ImageStore.Load(path, 120), MaxWidth = 100, MaxHeight = 64, HorizontalAlignment = HorizontalAlignment.Left, Margin = new Thickness(0, 5, 0, 0) }); }
                    catch { details.Children.Add(new TextBlock { Text = "图片无效或超出大小限制", Foreground = Brushes.DarkRed, FontSize = 12 }); }
                }
                details.Children.Add(sizeLabel); Grid.SetColumn(details, 1); row.Children.Add(details);
                var remove = new Button { Content = "移除", Padding = new Thickness(8, 4, 8, 4), FontSize = 12, Background = Brushes.Transparent, BorderThickness = new Thickness(0), VerticalAlignment = VerticalAlignment.Top, Margin = new Thickness(0, 4, 0, 0), ToolTip = "移除：" + path };
                remove.Click += delegate { attachments.Remove(attachmentPath); fileOnlyAttachments.Remove(attachmentPath); UpdateAttachments(); };
                Grid.SetColumn(remove, 2); row.Children.Add(remove);
                items.Children.Add(row);
            }
        }
        private async Task Send() {
            if (Selected == null || preview || sending || applyingUpdate) return;
            sending = true;
            var button = Find<Button>("SendButton"); button.IsEnabled = false;
            var input = Find<TextBox>("MessageInput");
            string peer = selectedId;
            string body = input.Text;
            var selectedPaths = attachments.ToArray();
            string wireBody = selectedPaths.Length > 0 ? body.TrimEnd() : body;
            try {
                var picturePaths = selectedPaths.Where(path => !fileOnlyAttachments.Contains(path) && File.Exists(path) && ImageStore.Supports(path)).ToArray();
                var ordinaryPaths = selectedPaths.Except(picturePaths).ToArray();
                var cachedImages = new Dictionary<string, string>();
                foreach (string path in picturePaths) cachedImages[path] = await Task.Run(() => images.Import(path));
                if (!String.IsNullOrEmpty(wireBody) || ordinaryPaths.Length > 0 || picturePaths.Length == 0) {
                    await core.SendMessage(peer, wireBody, ordinaryPaths);
                    string savedDraft;
                    if (drafts.TryGetValue(peer, out savedDraft) && savedDraft == body) drafts.Remove(peer);
                    if (selectedId == peer) { if (input.Text == body) input.Clear(); foreach (string path in ordinaryPaths) { attachments.Remove(path); fileOnlyAttachments.Remove(path); } }
                }
                foreach (string path in picturePaths) {
                    var result = await core.SendImage(peer, cachedImages[path]);
                    pendingImages["s-" + Attribute(result, "packet") + "-" + peer] = cachedImages[path];
                    if (selectedId == peer) attachments.Remove(path);
                }
                if (picturePaths.Length > 0 && String.IsNullOrEmpty(wireBody) && input.Text == body && selectedId == peer) { input.Clear(); drafts.Remove(peer); }
                UpdateAttachments();
                Find<Border>("NoticeBar").Visibility = Visibility.Collapsed;
                await Poll();
            } catch (Exception error) { Notice(error.Message); }
            finally { sending = false; UpdateAttachments(); button.IsEnabled = Selected != null; input.Focus(); }
        }
        private async Task<bool> HandleComposerEnter(ModifierKeys modifiers, bool repeating) {
            if (composingText) return false;
            if (modifiers == ModifierKeys.Shift) {
                var input = Find<TextBox>("MessageInput");
                int caret = input.SelectionStart;
                if (input.MaxLength > 0 && input.Text.Length - input.SelectionLength + Environment.NewLine.Length > input.MaxLength) return true;
                input.SelectedText = Environment.NewLine;
                input.Select(caret + Environment.NewLine.Length, 0);
                input.ScrollToEnd();
            } else if (modifiers == ModifierKeys.None && !repeating) await Send();
            return true;
        }
        private async Task Receive(XElement node) {
            fileJournal.Record("action", new Dictionary<string,ulong>{{"operation",2},{"direction",0}});
            try {
                string directory = preferences.ReceiveDirectory;
                if (preferences.AskDirectory) {
                    using (var chooser = new Forms.FolderBrowserDialog { Description = "选择附件保存目录（同名项目不会被覆盖）", SelectedPath = directory }) {
                        if (chooser.ShowDialog(new RuntimeAssets.DialogOwner(window)) != Forms.DialogResult.OK) return;
                        directory = chooser.SelectedPath;
                    }
                }
                Directory.CreateDirectory(directory);
                if (await RunOperation(() => core.ReceiveFiles(Attribute(node, "id"), directory))) { messageSignature = ""; await Poll(); }
            } catch (Exception error) { fileJournal.Record("local_failure",new Dictionary<string,ulong>{{"operation",2},{"direction",0},{"error",1}}); Notice("无法接收附件：" + error.Message); }
        }
        private async Task<bool> RunOperation(Func<Task> operation) {
            if (preview) { Notice("这是界面预览，实际收发请启动 LanTrans.exe。"); return false; }
            try { await operation(); return true; }
            catch (Exception error) { Notice(error.Message); return false; }
        }
        private void Notice(string message) { Text("NoticeText", message); Find<Border>("NoticeBar").Visibility = Visibility.Visible; }
        private void AddPeer() {
            var dialog = Dialog("添加 IP 设备", 430, 340);
            var panel = (StackPanel)dialog.Content;
            panel.Children.Add(Label("对方 IP 地址")); var address = new TextBox(); panel.Children.Add(address);
            panel.Children.Add(Label("端口（默认 2425）")); var portBox = new TextBox { Text = port.ToString() }; panel.Children.Add(portBox);
            panel.Children.Add(Button("发现设备", async delegate {
                int value;
                if (!Int32.TryParse(portBox.Text, out value) || value < 1 || value > 65535) { Notice("端口必须在 1 到 65535 之间。"); return; }
                if (await RunOperation(() => core.Discover(address.Text.Trim(), value))) { dialog.Close(); Notice(localVisible ? "发现请求已发出；设备响应后会出现在左侧。" : "已记住该地址；切回在线后会发送发现请求。"); }
            }));
            dialog.ShowDialog();
        }
        private void Settings() {
            CreateSettingsWindow().ShowDialog();
        }
        private Window CreateSettingsWindow() {
            var dialog = Dialog("LanTrans 设置 Ver. " + ProductVersion.Number, 560, 560);
            dialog.ResizeMode = ResizeMode.CanResize;
            dialog.MinWidth = 480; dialog.MinHeight = 420;
            dialog.MaxHeight = SystemParameters.WorkArea.Height;
            dialog.Resources = window.Resources;
            NameScope.SetNameScope(dialog, new NameScope());
            var panel = (StackPanel)dialog.Content;
            var layout = new Grid { Background = Brushes.White };
            layout.RowDefinitions.Add(new RowDefinition { Height = new GridLength(1, GridUnitType.Star) });
            layout.RowDefinitions.Add(new RowDefinition { Height = GridLength.Auto });
            var tabs = new TabControl { Margin=new Thickness(20,16,20,0), Style=(Style)window.FindResource("SettingsTabs") }; dialog.RegisterName("SettingsTabs",tabs); layout.Children.Add(tabs);
            Func<string,StackPanel> addTab = title => { var content=new StackPanel { Margin=new Thickness(16,16,16,16) }; var scroll=new ScrollViewer { Content=content, VerticalScrollBarVisibility=ScrollBarVisibility.Auto, HorizontalScrollBarVisibility=ScrollBarVisibility.Disabled }; tabs.Items.Add(new TabItem { Header=title, Style=(Style)window.FindResource("SettingsTab"), Content=scroll }); return content; };
            var footer = new StackPanel { Margin = new Thickness(28, 10, 28, 18) };
            Grid.SetRow(footer, 1); layout.Children.Add(footer);
            dialog.Content = layout;
            Action<string, FrameworkElement> register = (name, control) => dialog.RegisterName(name, control);
            panel=addTab("基本");
            panel.Children.Add(new TextBlock { Text = "本机设备标识：" + (String.IsNullOrEmpty(localDeviceId) ? "启动后显示" : localDeviceId.Substring(7, 16)), ToolTip = localDeviceId, Foreground = Contact.Paint("#687C88"), FontSize = 12, Margin = new Thickness(0, 6, 0, 0) });
            panel.Children.Add(Label("我的显示名称"));
            var nameBox = new TextBox { Text = preferences.DisplayName, MaxLength = 40 }; register("DisplayNameInput", nameBox); panel.Children.Add(nameBox);
            var close = Option("关闭窗口后收起到托盘，继续收发", preferences.CloseToTray); register("CloseToTrayOption", close); panel.Children.Add(close);
            panel=addTab("通知");
            var messages = Option("新消息提醒", preferences.MessageNotifications); register("MessageNotificationOption", messages); panel.Children.Add(messages);
            panel.Children.Add(Label("提醒方式"));
            var mode = new ComboBox { ItemsSource = new[] { "托盘气泡（不抢焦点）", "弹出会话（新消息同时显示气泡）", "气泡与弹窗同时提醒" }, SelectedIndex = preferences.NotificationMode, Padding = new Thickness(8, 6, 8, 6) }; register("NotificationModeInput", mode); panel.Children.Add(mode);
            var transfers = Option("文件传输完成 / 失败提醒", preferences.TransferNotifications); register("TransferNotificationOption", transfers); panel.Children.Add(transfers);
            var summary = Option("气泡中显示消息摘要", preferences.ShowPreview); register("ShowPreviewOption", summary); panel.Children.Add(summary);
            var sound = Option("播放系统提示音", preferences.PlaySound); register("PlaySoundOption", sound); panel.Children.Add(sound);
            panel=addTab("文件接收");
            panel.Children.Add(new TextBlock { Text = "图片会自动缓存并显示缩略图；PNG / JPEG / GIF / BMP，单张最多 50 MB。通过“文件”选择的附件按普通文件发送，不设文件大小上限。", TextWrapping = TextWrapping.Wrap, Foreground = Contact.Paint("#687C88"), FontSize = 12 });
            panel.Children.Add(Button("打开图片缓存目录（上限 256 MB）", delegate { Directory.CreateDirectory(images.Root); OpenDirectory(images.Root); }));
            panel.Children.Add(Label("默认保存目录"));
            var directoryRow = new DockPanel();
            var browse = new Button { Content = "选择…", Margin = new Thickness(8, 0, 0, 0), Padding = new Thickness(12, 7, 12, 7) }; DockPanel.SetDock(browse, Dock.Right); directoryRow.Children.Add(browse);
            var directory = new TextBox { Text = preferences.ReceiveDirectory }; register("ReceiveDirectoryInput", directory); directoryRow.Children.Add(directory); panel.Children.Add(directoryRow);
            browse.Click += delegate { using (var chooser = new Forms.FolderBrowserDialog { Description = "选择默认接收目录", SelectedPath = directory.Text }) { if (chooser.ShowDialog(new RuntimeAssets.DialogOwner(dialog)) == Forms.DialogResult.OK) directory.Text = chooser.SelectedPath; } };
            var ask = Option("每次接收时选择保存目录", preferences.AskDirectory); register("AskDirectoryOption", ask); panel.Children.Add(ask);
            panel.Children.Add(new TextBlock { Text = "附件始终手动接收，不覆盖同名项目，不自动打开文件。\n离线文字保存在本机，发送端运行时才能补发；附件传输需双方在线。", TextWrapping = TextWrapping.Wrap, Foreground = Contact.Paint("#80939C"), FontSize = 11, LineHeight = 21, Margin = new Thickness(0, 16, 0, 6) });
            var networkStatus = new TextBlock { Text = "能聊天但收不到文件时，请在发送文件的电脑上修复局域网连接。仅放行本地子网的 TCP / UDP " + port + " 端口，需要管理员授权；版本更新后规则继续生效。", TextWrapping = TextWrapping.Wrap, Foreground = Contact.Paint("#687C88"), FontSize = 12, Margin = new Thickness(0, 12, 0, 4) };
            var networkRepair = Button("修复本机局域网连接…", null); register("RepairNetworkButton", networkRepair); panel.Children.Add(networkStatus); panel.Children.Add(networkRepair);
            networkRepair.Click += async delegate {
                networkRepair.IsEnabled = false;
                try { await LanNetwork.RequestRepair(port); networkStatus.Text = "已添加本地子网 TCP / UDP " + port + " 的接收规则。请重新保存附件；若仍失败，请在另一端也执行修复，并检查第三方防火墙或网络隔离。"; }
                catch (Exception error) { networkStatus.Text = error.Message; }
                finally { networkRepair.IsEnabled = true; }
            };
            var printOption = Option("我可打印", preferences.PrintEnabled); register("PrintEnabledOption", printOption);
            panel=addTab("打印");
            var savePrinting = AddPrintingSettings(dialog, panel, () => printOption.IsChecked == true, printOption);
            var errorText = new TextBlock { TextWrapping = TextWrapping.Wrap, Foreground = Contact.Paint("#B14B34"), Margin = new Thickness(0, 0, 0, 8) }; register("SettingsError", errorText); footer.Children.Add(errorText);
            var save = Button("保存设置", async delegate {
                try {
                    string displayName = nameBox.Text.Trim();
                    if (String.IsNullOrEmpty(displayName) || Encoding.UTF8.GetByteCount(displayName) > 79 || displayName.Any(Char.IsControl)) throw new InvalidOperationException("显示名称不能为空、不能含控制字符，且不能超过 79 个 UTF-8 字节。");
                    if (String.IsNullOrWhiteSpace(directory.Text) || !Path.IsPathRooted(directory.Text)) throw new InvalidOperationException("请选择绝对路径作为保存目录。");
                    string fullDirectory = Path.GetFullPath(directory.Text.Trim());
                    Directory.CreateDirectory(fullDirectory);
                    dialog.IsEnabled = false;
                    await savePrinting();
                    var updated = new Preferences { DisplayName = displayName, CloseToTray = close.IsChecked == true, MessageNotifications = messages.IsChecked == true, NotificationMode = Math.Max(0, mode.SelectedIndex), TransferNotifications = transfers.IsChecked == true, ShowPreview = summary.IsChecked == true, PlaySound = sound.IsChecked == true, AskDirectory = ask.IsChecked == true, ReceiveDirectory = fullDirectory, PrintEnabled = printOption.IsChecked == true };
                    updated.Save(settingsPath);
                    preferences = updated;
                    if (!preview && core.IsRunning) { await core.SetProfile(displayName); await PublishPrintCapability(); await Poll(); }
                    dialog.Close();
                } catch (Exception error) { errorText.Text = "保存失败：" + error.Message; }
                finally { dialog.IsEnabled = true; }
            }); register("SaveSettingsButton", save);
            save.Style = (Style)window.FindResource("Primary");
            var actions = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right };
            var cancel = Button("取消", delegate { dialog.Close(); }); cancel.Margin = new Thickness(0, 6, 12, 0);
            actions.Children.Add(cancel); actions.Children.Add(save); footer.Children.Add(actions);
            panel=addTab("其他");
            panel.Children.Add(Button("清空聊天记录…", async delegate {
                if (MessageBox.Show(dialog, "仅清空本机聊天记录，不删除已接收文件，也不取消正在进行的传输或待补发消息。", "清空聊天记录", MessageBoxButton.OKCancel, MessageBoxImage.Warning) != MessageBoxResult.OK) return;
                try { await ClearHistory(); errorText.Text = "本机聊天记录已清空。"; }
                catch (Exception error) { errorText.Text = "清空失败：" + error.Message; }
            }));
            panel.Children.Add(Button("关于与开源许可", delegate {
                CreateAboutWindow(dialog).ShowDialog();
            }));
            panel.Children.Add(Button("退出 LanTrans", async delegate { dialog.Close(); await Quit(); }));
            panel.Children.Add(Button("导出传输诊断…", async delegate {
                var journalSave = new Microsoft.Win32.SaveFileDialog { FileName = "LanTrans-transfer-diagnostics.txt", Filter = "文本报告|*.txt" };
                if (journalSave.ShowDialog(dialog) == true) {
                    try { string report = await Task.Run(() => fileJournal.Report()); File.WriteAllText(journalSave.FileName,report,new UTF8Encoding(false)); }
                    catch { Notice("无法导出传输诊断，请选择可写入的位置。"); }
                }
            }));
            return dialog;
        }
        private TextBlock Section(string title) { return new TextBlock { Text = title, FontSize = 17, FontWeight = FontWeights.SemiBold, Margin = new Thickness(0, 18, 0, 4) }; }
        private Window CreateAboutWindow(Window owner) {
            var about = new Window { Title = "关于与开源许可 · Ver. " + ProductVersion.Number, Icon = RuntimeAssets.WindowIcon(), Owner = owner, Width = 600, Height = 520, MinWidth = 440, MinHeight = 360, WindowStartupLocation = WindowStartupLocation.CenterOwner, FontFamily = window.FontFamily, Background = Brushes.White };
            var tabs = new TabControl { Margin = new Thickness(14) };
            foreach (var entry in new[] { new[] { "使用说明", "README.zh-CN.md" }, new[] { "开源许可", "IPMSG-LICENSE.txt" }, new[] { "第三方声明", "THIRD-PARTY-NOTICES.txt" } })
                tabs.Items.Add(new TabItem { Header = entry[0], Content = new TextBox { Text = RuntimeAssets.ReadText(entry[1]), IsReadOnly = true, AcceptsReturn = true, TextWrapping = TextWrapping.Wrap, VerticalScrollBarVisibility = ScrollBarVisibility.Auto, FontSize = 13, Margin = new Thickness(8) } });
            about.Content = tabs;
            return about;
        }
        private CheckBox Option(string title, bool value) { return new CheckBox { Content = title, IsChecked = value, Margin = new Thickness(0, 12, 0, 0), Foreground = Contact.Paint("#55716B") }; }
        private async Task ClearHistory() {
            if (!preview && core.IsRunning) {
                var state = await core.Snapshot();
                foreach (var message in state.Element("messages").Elements("message")) hiddenMessages.Add(Attribute(message, "id"));
            }
            foreach (string id in history.Keys) hiddenMessages.Add(id);
            history.Clear(); unreadPeers.Clear(); UpdateTray();
            historyDirty = true; SaveHistory(); messageSignature = null; UpdateConversation();
        }
        private Window Dialog(string title, double width, double height) { return new Window { Title = title, Icon = RuntimeAssets.WindowIcon(), Owner = window, Width = width, Height = height, ResizeMode = ResizeMode.NoResize, WindowStartupLocation = WindowStartupLocation.CenterOwner, FontFamily = window.FontFamily, FontSize = 13, Background = Brushes.White, Content = new StackPanel { Margin = new Thickness(28) } }; }
        private TextBlock Label(string value) { return new TextBlock { Text = value, Margin = new Thickness(0, 10, 0, 8), Foreground = Contact.Paint("#55716B") }; }
        private async Task Quit() {
            if (quitting) return;
            if (printingImage || configuringPrint || choosingPrint || requestingPrint > 0 || (remotePrint != null && (remotePrint.IsSubmitting || remotePrint.IsReceiving))) { Notice("图片正在提交打印、补传或配置，请稍候再退出。"); return; }
            quitting = true;
            timer.Stop(); SaveHistory();
            try { if (!preview && core.IsRunning) fileJournal.Observe(await core.Snapshot()); } catch { }
            try { if (!preview && core.IsRunning) await core.Stop(); }
            catch (Exception error) { quitting = false; Notice("引擎停止失败：" + error.Message); return; }
            core.Dispose();
            fileJournal.Record("action",new Dictionary<string,ulong>{{"operation",4},{"direction",2}});
            await Task.Run(() => fileJournal.Flush());
            window.Close(); Application.Current.Shutdown();
        }
        private void LoadHistory() {
            try {
                if (!File.Exists(storage)) return;
                var saved = XElement.Load(storage);
                if (Attribute(saved, "identitySchema") != "machine-v1") {
                    string backup = Path.Combine(Path.GetDirectoryName(storage), "history.legacy-" + DateTime.Now.ToString("yyyyMMdd-HHmmss") + "-" + Guid.NewGuid().ToString("N").Substring(0, 8) + ".xml");
                    File.Copy(storage, backup, false);
                    Notice("联系人标识已升级。旧聊天记录已单独归档，未按 IP 或名称合并，以免混淆不同机器。归档：" + backup);
                    historyDirty = true;
                    return;
                }
                if (saved.Element("hidden") != null) foreach (var node in saved.Element("hidden").Elements("id")) hiddenMessages.Add(node.Value);
                foreach (var node in saved.Element("messages").Elements("message")) history[Attribute(node, "id")] = new XElement(node);
                foreach (var node in history.Values.Where(value => Attribute(value, "imageState") == "receiving")) ImageChanged(node, "error", "上次图片接收未完成，请让对方重新发送。");
                foreach (var node in saved.Element("contacts").Elements("contact")) contacts[Attribute(node, "id")] = new Contact { Id = Attribute(node, "id"), Name = Attribute(node, "name"), Address = Attribute(node, "address"), Group = Attribute(node, "group"), Machine = Attribute(node, "machine") };
                UpdateContacts(true);
            } catch { Notice("本机历史记录无法读取，通信功能仍可使用。"); }
        }
        private bool SaveHistory() {
            if (preview) return true;
            try {
                Directory.CreateDirectory(Path.GetDirectoryName(storage));
                var saved = new XElement("lantrans", new XAttribute("identitySchema", "machine-v1"), new XElement("hidden", hiddenMessages.Select(id => new XElement("id", id))), new XElement("contacts", contacts.Values.Select(contact => new XElement("contact", new XAttribute("id", contact.Id), new XAttribute("name", contact.Name ?? ""), new XAttribute("address", contact.Address ?? ""), new XAttribute("group", contact.Group ?? ""), new XAttribute("machine", contact.Machine ?? "")))), new XElement("messages", history.Values.OrderBy(node => Int64.Parse(Attribute(node, "time"))).TakeLastCompat(3000).Select(node => new XElement(node))));
                saved.Save(storage + ".tmp");
                if (File.Exists(storage)) File.Replace(storage + ".tmp", storage, null); else File.Move(storage + ".tmp", storage);
                historyDirty = false; lastSaved = DateTime.UtcNow;
                return true;
            } catch (Exception error) { Notice("历史记录保存失败：" + error.Message); return false; }
        }
        private void SeedPreview() {
            long now = (long)(DateTime.UtcNow - new DateTime(1970, 1, 1)).TotalSeconds;
            contacts["studio"] = new Contact { Id = "studio", Name = "林晓", Address = "192.168.1.108", Group = "设计工作室", Machine = "DESIGN-02", Online = true, Encryption = true };
            contacts["chen"] = new Contact { Id = "chen", Name = "陈屿", Address = "192.168.1.116", Group = "产品研发", Machine = "DEV-01", Online = true, Encryption = true };
            contacts["meeting"] = new Contact { Id = "meeting", Name = "会议室电脑", Address = "192.168.1.125", Group = "公共设备", Machine = "MEETING", Online = true };
            contacts["zhou"] = new Contact { Id = "zhou", Name = "周宁", Address = "192.168.1.131", Group = "产品研发", Machine = "DEV-03", Online = false, Encryption = true };
            var examples = new[] {
                new XElement("message", new XAttribute("id", "preview1"), new XAttribute("peer", "studio"), new XAttribute("name", "林晓"), new XAttribute("direction", "in"), new XAttribute("time", now-450), new XAttribute("delivery", "received"), new XAttribute("encrypted", "1"), new XElement("body", "新版界面的设计稿整理好了，发给你看看。"), new XElement("files", "")),
                new XElement("message", new XAttribute("id", "preview2"), new XAttribute("peer", "studio"), new XAttribute("name", "林晓"), new XAttribute("direction", "out"), new XAttribute("time", now-380), new XAttribute("delivery", "delivered"), new XAttribute("encrypted", "1"), new XElement("body", "收到，直接把整个文件夹传过来就好。"), new XElement("files", "")),
                new XElement("message", new XAttribute("id", "preview3"), new XAttribute("peer", "studio"), new XAttribute("name", "林晓"), new XAttribute("direction", "in"), new XAttribute("time", now-230), new XAttribute("delivery", "received"), new XAttribute("encrypted", "1"), new XAttribute("transfer", "offered"), new XElement("body", "源文件和图标也都在里面。"), new XElement("files", "LanTrans 界面设计"), new XElement("attachments", new XElement("attachment", new XAttribute("name", "LanTrans 界面设计"), new XAttribute("type", "folder"))))
            };
            foreach (var node in examples) history[Attribute(node, "id")] = node;
            selectedId = "studio"; UpdateContacts(true); UpdateConversation();
            UpdateVisibility(); Text("PeerCount", "3 台设备在线 · 示例数据");
            Notice("界面预览 · 此窗口中的联系人和消息为示例；正常启动使用真实局域网数据。");
        }
        private void Render(string path) {
            try {
                window.UpdateLayout();
                var visual = (FrameworkElement)window.Content;
                var dpi = VisualTreeHelper.GetDpi(visual);
                var bitmap = new RenderTargetBitmap((int)Math.Ceiling(visual.ActualWidth * dpi.DpiScaleX), (int)Math.Ceiling(visual.ActualHeight * dpi.DpiScaleY), 96 * dpi.DpiScaleX, 96 * dpi.DpiScaleY, PixelFormats.Pbgra32);
                bitmap.Render(visual);
                var encoder = new PngBitmapEncoder(); encoder.Frames.Add(BitmapFrame.Create(bitmap));
                using (var file = File.Create(path)) encoder.Save(file);
            } finally { quitting = true; Application.Current.Shutdown(); }
        }
    }
    internal static class EnumerableCompat {
        public static IEnumerable<T> TakeLastCompat<T>(this IEnumerable<T> source, int count) { var queue = new Queue<T>(); foreach (var value in source) { queue.Enqueue(value); if (queue.Count > count) queue.Dequeue(); } return queue; }
    }
    internal static class Program {
        internal static string HealthFile;
        internal static bool StartHidden;
        [STAThread]
        private static void Main(string[] args) {
            AppContext.SetSwitch("Switch.System.Windows.DoNotScaleForDpiChanges", false);
            if (args.Length == 2 && args[0] == "--repair-network") {
                try { LanNetwork.Repair(Int32.Parse(args[1], System.Globalization.CultureInfo.InvariantCulture)); }
                catch (Exception error) { MessageBox.Show("局域网连接修复失败：" + error.GetBaseException().Message, "LanTrans"); Environment.ExitCode = 1; }
                return;
            }
            if (!RuntimeAssets.FrameworkAvailable()) { MessageBox.Show("请先安装 .NET Framework 4.8，再运行 LanTrans。", "LanTrans"); return; }
            int port = 2425;
            string render = null;
            for (int index = 0; index < args.Length; index++) {
                if (args[index] == "--port" && index+1 < args.Length) { Int32.TryParse(args[++index], out port); }
                else if (args[index] == "--render" && index+1 < args.Length) render = Path.GetFullPath(args[++index]);
                else if (args[index] == "--update-health" && index+1 < args.Length) HealthFile = Path.GetFullPath(args[++index]);
                else if (args[index] == "--start-hidden") StartHidden = true;
            }
            if (port < 1 || port > 65535) { MessageBox.Show("端口必须在 1 到 65535 之间。", "LanTrans"); return; }
            bool preview = args.Contains("--preview") || render != null;
            Mutex instance;
            if (!RuntimeAssets.TryAcquireInstance(out instance)) { MessageBox.Show("这台电脑已有 LanTrans 实例在运行，请从系统托盘打开。不能通过复制程序、修改端口或不同用户会话启动多个实例。", "LanTrans"); return; }
            using (instance) {
                if (!preview) {
                    // A legacy launcher may start us immediately after shutdown. Allow
                    // only update launches a bounded settling period on the same port.
                    if (HealthFile != null) {
                        try { UpdatePort.WaitUntilReleased(port,TimeSpan.FromSeconds(15)); }
                        catch(Exception error) { Directory.CreateDirectory(Release.UpdateRoot); File.AppendAllText(Path.Combine(Release.UpdateRoot,"startup.log"),DateTime.UtcNow.ToString("o")+" "+error.Message+Environment.NewLine); return; }
                    }
                    else if (UpdatePort.IsListening(port)) { MessageBox.Show("端口 " + port + " 已被其他程序占用。LanTrans 不会自动切换端口，请先退出旧版或释放该端口，再重新启动。", "LanTrans"); return; }
                }
                var app = new Application { ShutdownMode = ShutdownMode.OnExplicitShutdown };
                app.DispatcherUnhandledException += (sender, error) => { if (app.MainWindow != null) MessageBox.Show(app.MainWindow, error.Exception.Message, "LanTrans"); else MessageBox.Show(error.Exception.Message, "LanTrans"); error.Handled = true; };
                new Shell(port, preview, render);
                app.Run();
            }
        }
    }
}
