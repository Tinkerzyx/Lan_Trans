using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Interop;
using System.Windows.Media;
using System.Xml.Linq;
using Forms = System.Windows.Forms;

namespace LanTrans {
    internal sealed partial class Shell {
        private RemotePrintService remotePrint;
        // Both the remote service and manual preview printing use the same backend.
        private IPrintBackend printBackend = new WindowsPrintBackend();
        private bool configuringPrint, choosingPrint, printReady, printFault, missingPromptOpen;
        private int requestingPrint;
        private DateTime nextPrintHealth;
        private readonly Queue<PrintTaskRecord> missingPrints = new Queue<PrintTaskRecord>();
        private void InitializePrinting() {
            try {
                remotePrint = new RemotePrintService(Path.Combine(Path.GetDirectoryName(storage), "printing"), images, printBackend,
                    (peer, packet) => { XElement image; return history.TryGetValue("r-" + peer + "-" + packet, out image) ? image : null; },
                    (peer, packet, path) => {
                        XElement image;
                        if (history.TryGetValue("r-" + peer + "-" + packet, out image)) { image.SetAttributeValue("imagePath", path); ImageChanged(image, "ready"); SaveHistory(); }
                    },
                    async (peer, xml, path) => {
                        Contact contact; if (!contacts.TryGetValue(peer, out contact) || !contact.Online || !contact.PrintProtocol) throw new IOException("对方不在线或尚未升级打印功能。");
                        await core.SendControl(peer, xml, path);
                    });
                remotePrint.receive = async (id, directory) => { await core.ReceiveFiles(id, directory); };
                remotePrint.Changed = delegate { window.Dispatcher.BeginInvoke(new Action(() => { messageSignature = null; UpdateConversation(); })); };
                remotePrint.Missing = job => { missingPrints.Enqueue(job); window.Dispatcher.BeginInvoke(new Action(async () => await ShowMissingPrint())); };
            } catch (Exception error) { printFault = true; Notice("打印服务未启动：" + error.Message); }
        }
        private async Task<bool> CheckPrintBindings() {
            if (remotePrint == null) return false;
            try {
                await Task.Run(() => { foreach (string tier in new[] { "high", "standard" }) NativePhotoPrinter.Validate(PhotoPrintProfile.Load(remotePrint.BindingPath(tier))); });
                return true;
            } catch { return false; }
        }
        private async Task PublishPrintCapability() {
            printReady = !printFault && preferences.PrintEnabled && await CheckPrintBindings();
            if (remotePrint != null) remotePrint.Enabled = printReady;
            if (core.IsRunning) await core.SetPrintPolicy(printReady);
            nextPrintHealth = DateTime.UtcNow.AddSeconds(30);
        }
        private async Task PrintTick(XElement state) {
            if (remotePrint == null || printFault) return;
            try {
                if (DateTime.UtcNow >= nextPrintHealth && !configuringPrint && !remotePrint.IsSubmitting) await PublishPrintCapability();
                remotePrint.AllowSubmission = !printingImage && !configuringPrint && !choosingPrint;
                await remotePrint.Tick(state);
                var consumed = state.Element("messages").Elements("message").Where(n => (string)n.Attribute("direction") == "in" &&
                    ((string)n.Attribute("kind") == "control" || ((string)n.Attribute("kind") == "repair" && new[] { "complete", "error", "unavailable" }.Contains((string)n.Attribute("transfer")))));
                await core.ReleaseControls(String.Join("\n", consumed.Select(n => (string)n.Attribute("id"))));
            } catch (Exception error) {
                printFault = true; printReady = false; remotePrint.Enabled = false;
                Notice("打印服务已暂停以保护任务记录：" + error.Message);
            }
            if (printFault) { try { await core.SetPrintPolicy(false); } catch { } }
        }
        private PhotoPrintProfile ChoosePrintBinding(Window owner, string tier) {
            var chooser = new Window { Title = "指定" + (tier == "high" ? "高质量" : "标准") + "图片打印预设", Owner = owner, Icon = RuntimeAssets.WindowIcon(), Width = 420, SizeToContent=SizeToContent.Height, WindowStartupLocation = WindowStartupLocation.CenterOwner, ResizeMode = ResizeMode.CanResize, Background = Brushes.White, FontFamily = window.FontFamily, FontSize=13 };
            chooser.Resources = window.Resources;
            var panel = new StackPanel { Margin = new Thickness(20) }; chooser.Content = panel;
            panel.Children.Add(new TextBlock { Text = "选择打印机，再在原厂窗口中选择要绑定的预设。", TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 0, 0, 16) });
            var queues = new ComboBox { ItemsSource = System.Drawing.Printing.PrinterSettings.InstalledPrinters.Cast<string>().ToList(), Padding = new Thickness(8) };
            if (queues.Items.Count > 0) queues.SelectedIndex = 0;
            if (remotePrint != null && File.Exists(remotePrint.BindingPath(tier))) { try { queues.SelectedItem = PhotoPrintProfile.Load(remotePrint.BindingPath(tier)).Printer; } catch { } }
            panel.Children.Add(queues);
            var errorText = new TextBlock { Foreground = Contact.Paint("#B14B34"), TextWrapping = TextWrapping.Wrap, Margin = new Thickness(0, 8, 0, 0) }; panel.Children.Add(errorText);
            PhotoPrintProfile result = null;
            var actions=new StackPanel { Orientation=Orientation.Horizontal,HorizontalAlignment=HorizontalAlignment.Right,Margin=new Thickness(0,12,0,0) };panel.Children.Add(actions);
            var cancel=Button("取消",delegate {chooser.DialogResult=false;});cancel.Margin=new Thickness(0,0,10,0);cancel.Width=88;cancel.Height=36;actions.Children.Add(cancel);
            var bind=Button("打开驱动，指定预设", delegate {
                try {
                    if (queues.SelectedItem == null) throw new IOException("请选择已安装的打印机。");
                    configuringPrint = true;
                    result = NativePhotoPrinter.Capture(new WindowInteropHelper(chooser).Handle, queues.SelectedItem.ToString());
                    result.Name = tier == "high" ? "高质量图片" : "标准图片"; chooser.DialogResult = true;
                } catch (OperationCanceledException) { }
                catch (Exception error) { errorText.Text = error.Message; }
                finally { configuringPrint = false; }
            });bind.Style=(Style)window.FindResource("Primary");bind.Margin=new Thickness(0);bind.Height=36;actions.Children.Add(bind);
            return chooser.ShowDialog() == true ? result : null;
        }
        private Func<Task> AddPrintingSettings(Window dialog, StackPanel panel, Func<bool> enabled, CheckBox option) {
            panel.Children.Add(option);
            panel.Children.Add(new TextBlock { Text = "向局域网公开图片打印能力。请先分别绑定高质量和标准预设；文档（Word / PDF）暂未开放。", TextWrapping = TextWrapping.Wrap, FontSize = 12, Foreground = Contact.Paint("#687C88"), Margin = new Thickness(0, 8, 0, 4) });
            var selected = new Dictionary<string, PhotoPrintProfile>();
            foreach (string value in new[] { "high", "standard" }) {
                string tier = value;
                var text = new TextBlock { Text = "未绑定", TextWrapping = TextWrapping.Wrap, Foreground = Contact.Paint("#687C88"), Margin = new Thickness(0, 6, 0, 4) };
                if (remotePrint != null && File.Exists(remotePrint.BindingPath(tier))) { try { text.Text = PhotoPrintProfile.Load(remotePrint.BindingPath(tier)).Printer; } catch { text.Text = "绑定已失效，请重新指定"; } }
                string label = tier == "high" ? "高质量" : "标准";
                var button = Button(label + "：指定预设", delegate {
                    var profile = ChoosePrintBinding(dialog, tier);
                    if (profile != null) { selected[tier] = profile; text.Text = profile.Printer + "（保存设置后生效）"; }
                });
                dialog.RegisterName(tier == "high" ? "BindHighPrintButton" : "BindStandardPrintButton", button);
                panel.Children.Add(button); panel.Children.Add(text);
            }
            panel.Children.Add(new TextBlock { Text = "文档打印 · Word / PDF（暂未实现）", Foreground = Contact.Paint("#9AA6AF"), Margin = new Thickness(0, 8, 0, 0) });
            return async delegate {
                bool allow = enabled();
                if (remotePrint == null) { if (allow) throw new IOException("打印任务日志不可用，请先处理打印服务错误。"); return; }
                configuringPrint = true;
                try { await Task.Run(() => {
                foreach (string tier in new[] { "high", "standard" }) {
                    PhotoPrintProfile profile;
                    if (!selected.TryGetValue(tier, out profile) && File.Exists(remotePrint.BindingPath(tier))) profile = PhotoPrintProfile.Load(remotePrint.BindingPath(tier));
                    if (allow && profile == null) throw new IOException("请先分别绑定高质量与标准图片打印预设。");
                    if (profile != null && allow) NativePhotoPrinter.Validate(profile);
                }
                // Captured profiles are already validated by the driver. Persist on explicit settings save.
                foreach (var pair in selected) pair.Value.Save(remotePrint.BindingPath(pair.Key));
                }); } finally { configuringPrint = false; }
            };
        }
        private string PrintSignature(XElement message) {
            if (remotePrint == null) return ""; var job = remotePrint.Latest(Attribute(message, "id"));
            return job == null ? "" : job.Xml().ToString(SaveOptions.DisableFormatting) + (job.LastHeard != DateTime.MinValue && DateTime.UtcNow - job.LastHeard > TimeSpan.FromSeconds(15));
        }
        private FrameworkElement RemotePrintAction(XElement message) {
            if (remotePrint == null) return null;
            string id = Attribute(message, "id"), peer = Attribute(message, "peer"); Contact contact; contacts.TryGetValue(peer, out contact);
            var job = remotePrint.Latest(id); bool capable = contact != null && contact.Online && contact.PrintImages;
            if (Attribute(message, "direction") != "out") return job == null ? null : new TextBlock { Text = "对方请求 · " + RemotePrintService.Caption(job), TextWrapping = TextWrapping.Wrap, FontSize = 12, MaxWidth = 280, Margin = new Thickness(0, 7, 0, 0), Foreground = Contact.Paint("#55716B") };
            if (!capable && job == null) return null;
            if (job == null) return null;
            var panel = new StackPanel { Margin = new Thickness(0, 7, 0, 0), MaxWidth = 280 };
            if (job != null) {
                string caption = RemotePrintService.Caption(job);
                if (!RemotePrintService.Terminal(job.State) && (!capable || (job.LastHeard != DateTime.MinValue && DateTime.UtcNow - job.LastHeard > TimeSpan.FromSeconds(15)))) caption += "\n对方状态暂未同步，显示最后已知状态";
                panel.Children.Add(new TextBlock { Text = caption, TextWrapping = TextWrapping.Wrap, FontSize = 12, Foreground = Contact.Paint("#55716B") });
                if (job.State == "file_missing") panel.Children.Add(Button("重新发送原图并继续打印", async delegate { await ConfirmRepair(job); }));
            }
            return panel;
        }
        private Button RemotePrintButton(XElement message) {
            if (remotePrint == null || Attribute(message,"direction") != "out") return null;
            string id=Attribute(message,"id"), peer=Attribute(message,"peer"); Contact contact; contacts.TryGetValue(peer,out contact);
            var job=remotePrint.Latest(id); bool capable=contact!=null && contact.Online && contact.PrintImages;
            if (!capable) return null;
            var print = Button("⎙", async delegate {
                try {
                    await RequestRemoteImagePrint(message, window);
                } catch (Exception error) { Notice("打印请求失败：" + error.Message); }
            });
            print.Content=new Image { Source=RuntimeAssets.PrintIcon(), Width=22, Height=22, Stretch=Stretch.Uniform };
            System.Windows.Automation.AutomationProperties.SetName(print, "请求对方打印图片");
            print.ToolTip = "请求对方用其本机绑定的预设打印这张图片";
            print.IsEnabled = capable && (job == null || RemotePrintService.Terminal(job.State)) && Attribute(message, "transfer") == "complete" && !printFault;
            print.Background=Contact.Paint("#F8FAFC"); print.Padding=new Thickness(7); print.Margin=new Thickness(0,0,6,6);
            return print;
        }
        private bool RemoteImagePrintReady(XElement message, out string reason) {
            reason = "";
            if (remotePrint == null || printFault) { reason = "打印服务不可用。"; return false; }
            if (applyingUpdate || quitting) { reason = "程序正在更新或退出，请稍后再试。"; return false; }
            if (message == null || Attribute(message, "direction") != "out") { reason = "原图片消息已不存在。"; return false; }
            string peer = Attribute(message, "peer"); Contact contact;
            if (!contacts.TryGetValue(peer, out contact) || !contact.Online || !contact.PrintImages || !contact.PrintProtocol) { reason = "对方离线或未启用兼容的图片打印。"; return false; }
            var job = remotePrint.Latest(Attribute(message, "id"));
            if (job != null && !RemotePrintService.Terminal(job.State)) { reason = "这张图片已有未结束的打印任务。"; return false; }
            if (Attribute(message, "transfer") != "complete") { reason = "请先等待图片传输完成。"; return false; }
            string path = Attribute(message, "imagePath");
            if (!images.Owns(path) || !File.Exists(path)) { reason = "本机原图已丢失，无法请求打印。"; return false; }
            return true;
        }
        private async Task<bool> RequestRemoteImagePrint(XElement displayed, Window owner) {
            string id = Attribute(displayed, "id"), peer = Attribute(displayed, "peer"), shownPath = Attribute(displayed, "imagePath"), reason = ""; XElement current;
            if (!history.TryGetValue(id, out current) || Attribute(current, "peer") != peer || !RemoteImagePrintReady(current, out reason))
                throw new IOException(current == null || Attribute(current, "peer") != peer ? "原图片消息已不存在。" : reason);
            if (!String.Equals(Attribute(current, "imagePath"), shownPath, StringComparison.OrdinalIgnoreCase)) throw new IOException("图片缓存已变化，请重新打开图片后打印。");
            Contact contact = contacts[peer];
            var choice = ChoosePrintParameters(owner, contact.Name, true, true); if (choice == null) return false;
            // A nested dialog leaves the dispatcher running: recheck identity and readiness
            // after confirmation before making the persistent network request.
            if (!history.TryGetValue(id, out current) || Attribute(current, "peer") != peer || !RemoteImagePrintReady(current, out reason))
                throw new IOException(current == null || Attribute(current, "peer") != peer ? "原图片消息已不存在。" : reason);
            if (!String.Equals(Attribute(current, "imagePath"), shownPath, StringComparison.OrdinalIgnoreCase)) throw new IOException("图片缓存已变化，请重新打开图片后打印。");
            requestingPrint++;
            try {
                await remotePrint.Request(peer, id, choice.Quality, Attribute(current, "imagePath"), choice.AutoRotate);
                messageSignature = null; UpdateConversation(); return true;
            } finally { requestingPrint--; }
        }
        private sealed class PrintChoice { internal string Quality; internal bool AutoRotate; }
        private PrintChoice ChoosePrintParameters(Window owner, string name, bool standardAvailable, bool highAvailable) {
            if (!standardAvailable && !highAvailable) throw new IOException("请先在设置中指定图片打印预设。");
            if (choosingPrint) throw new IOException("请先完成当前打印参数选择。");
            var dialog = Dialog(name == null ? "图片打印" : "请求图片打印", 350, 240); dialog.Resources = window.Resources; dialog.Owner = owner ?? window;
            dialog.SizeToContent=SizeToContent.Height; dialog.ShowInTaskbar=false; dialog.ResizeMode=ResizeMode.CanResize;
            var panel=(StackPanel)dialog.Content; panel.Margin=new Thickness(20);
            panel.Children.Add(new TextBlock { Text=name == null ? "在本机打印这张图片" : "由 "+name+" 打印这张图片", FontSize=15, FontWeight=FontWeights.SemiBold, TextWrapping=TextWrapping.Wrap, Margin=new Thickness(0,0,0,18) });
            var choices=new Grid { Margin=new Thickness(0,0,0,20) }; panel.Children.Add(choices);
            choices.ColumnDefinitions.Add(new ColumnDefinition { Width=new GridLength(82) }); choices.ColumnDefinitions.Add(new ColumnDefinition { Width=new GridLength(100) }); choices.ColumnDefinitions.Add(new ColumnDefinition());
            choices.RowDefinitions.Add(new RowDefinition { Height=new GridLength(32) }); choices.RowDefinitions.Add(new RowDefinition { Height=new GridLength(32) });
            Action<UIElement,int,int> place=(element,r,c)=>{Grid.SetRow(element,r);Grid.SetColumn(element,c);choices.Children.Add(element);};
            place(new TextBlock { Text="图片质量：",VerticalAlignment=VerticalAlignment.Center },0,0);
            var standard=new RadioButton { Content="标准",IsChecked=standardAvailable,IsEnabled=standardAvailable,GroupName="quality",VerticalAlignment=VerticalAlignment.Center }; var high=new RadioButton { Content="高质量",IsChecked=!standardAvailable && highAvailable,IsEnabled=highAvailable,GroupName="quality",VerticalAlignment=VerticalAlignment.Center };
            if (!standardAvailable) standard.ToolTip="尚未绑定标准图片打印预设";
            if (!highAvailable) high.ToolTip="尚未绑定高质量图片打印预设";
            place(standard,0,1);place(high,0,2);
            place(new TextBlock { Text="自动旋转：",VerticalAlignment=VerticalAlignment.Center },1,0);
            var yes=new RadioButton { Content="是",IsChecked=true,GroupName="rotate",VerticalAlignment=VerticalAlignment.Center };var no=new RadioButton { Content="否",GroupName="rotate",VerticalAlignment=VerticalAlignment.Center };
            place(yes,1,1);place(no,1,2);
            PrintChoice selected = null; var actions=new StackPanel { Orientation=Orientation.Horizontal, HorizontalAlignment=HorizontalAlignment.Right };panel.Children.Add(actions);
            var cancel=Button("取消",delegate { dialog.DialogResult=false; }); cancel.Width=94;cancel.Height=36;cancel.Margin=new Thickness(0,0,10,0); actions.Children.Add(cancel);
            var confirm=Button("确定打印", delegate { selected = new PrintChoice { Quality=high.IsChecked==true?"high":"standard", AutoRotate=yes.IsChecked==true }; dialog.DialogResult = true; }); confirm.Width=94;confirm.Height=36;confirm.Margin=new Thickness(0); confirm.Style=(Style)window.FindResource("Primary");actions.Children.Add(confirm);
            choosingPrint = true;
            if (remotePrint != null) remotePrint.AllowSubmission = false;
            try { return dialog.ShowDialog() == true ? selected : null; }
            finally { choosingPrint = false; }
        }
        private async Task ConfirmRepair(PrintTaskRecord job) {
            if (job.State != "file_missing") return;
            var dialog = Dialog("接收方图片已丢失", 440, 250); dialog.Resources = window.Resources;
            var panel = (StackPanel)dialog.Content;
            panel.Children.Add(new TextBlock { Text = "对方找不到这条消息的原图。是否补传原图，并继续当前打印任务？\n补传不会增加新的图片聊天消息。", TextWrapping = TextWrapping.Wrap });
            panel.Children.Add(Button("重新发送", delegate { dialog.DialogResult = true; }));
            panel.Children.Add(Button("暂不发送", delegate { dialog.DialogResult = false; }));
            if (dialog.ShowDialog() == true) { try { await remotePrint.Repair(job); } catch (Exception error) { Notice("补传失败：" + error.Message); } }
            messageSignature = null; UpdateConversation();
        }
        private async Task ShowMissingPrint() {
            if (missingPromptOpen) return; missingPromptOpen = true;
            try { while (missingPrints.Count > 0) { var job = missingPrints.Dequeue(); if (job.State == "file_missing") await ConfirmRepair(job); } }
            finally { missingPromptOpen = false; }
        }
    }
}
