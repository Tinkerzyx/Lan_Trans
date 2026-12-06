using System;
using System.IO;
using System.Diagnostics;
using System.Reflection;
using System.Collections.Generic;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using System.Linq;
using System.Xml.Linq;
using System.Windows.Documents;
using System.Windows.Navigation;
using System.Runtime.InteropServices;
using System.Windows.Interop;

internal static class UiSmoke {
    [StructLayout(LayoutKind.Sequential)] private struct NativeRect { public int Left,Top,Right,Bottom; }
    [DllImport("user32.dll")] private static extern bool GetWindowRect(IntPtr handle,out NativeRect rect);
    [DllImport("user32.dll")] private static extern bool GetClientRect(IntPtr handle,out NativeRect rect);
    private static int FrameHeight(Window window) { NativeRect outer,client;var handle=new WindowInteropHelper(window).Handle;if(!GetWindowRect(handle,out outer)||!GetClientRect(handle,out client)) throw new Exception("Cannot measure native window frame");return (outer.Bottom-outer.Top)-(client.Bottom-client.Top); }
    [STAThread]
    private static int Main(string[] arguments) {
        VerifyAssets(arguments[1]);
        var app = new Application { ShutdownMode = ShutdownMode.OnExplicitShutdown };
        app.DispatcherUnhandledException += (sender, error) => {
            File.WriteAllText(arguments[1] + ".error.txt", error.Exception.ToString());
            error.Handled = true;
            app.Shutdown(1);
        };
        int port = Int32.Parse(arguments[0]);
        var shell = new LanTrans.Shell(port, false, null);
        var timer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(400) };
        int attempts = 0;
        int result = 1;
        timer.Tick += async delegate {
            if (++attempts > 45) { timer.Stop(); app.Shutdown(1); return; }
            var window = app.MainWindow;
            var status = (TextBlock)window.FindName("ConnectionLabel");
            if (status.Text != "● 局域网已就绪") return;
            if (((StackPanel)window.FindName("MessagePanel")).Children.Count == 0) throw new InvalidOperationException("Empty-state view was not rendered.");
            timer.Stop();
            var engine = (LanTrans.NativeEngine)typeof(LanTrans.Shell).GetField("core", BindingFlags.Instance | BindingFlags.NonPublic).GetValue(shell);
            var snapshot = await engine.Snapshot();
            if ((string)snapshot.Attribute("engine") != "in-process" || (int)snapshot.Attribute("pid") != Process.GetCurrentProcess().Id)
                throw new InvalidOperationException("The engine must run in the UI host process " + Process.GetCurrentProcess().Id + ": " + snapshot);
            ((DispatcherTimer)typeof(LanTrans.Shell).GetField("timer", BindingFlags.Instance | BindingFlags.NonPublic).GetValue(shell)).Stop();
            await VerifyProduct(shell, window, engine, arguments[1]);
            await VerifyIdentityHistory(shell, window, engine);
            await VerifyImages(shell, window, engine, arguments[1]);
            await VerifyPreviewPrinting(shell, window, arguments[1]);
            await VerifyAttachments(shell, window, arguments[1]);
            await VerifyPrintingUi(shell, window, arguments[1]);
            await VerifyBubbleLayout(shell, window, arguments[1]);
            Render(window, arguments[1]);
            result = 0;
            Console.WriteLine("PASS WPF startup, real core connection, two-column layout and attachment interactions");
            var preferences = (LanTrans.Preferences)typeof(LanTrans.Shell).GetField("preferences", BindingFlags.Instance | BindingFlags.NonPublic).GetValue(shell);
            preferences.CloseToTray = false;
            window.Close();
        };
        timer.Start();
        int exitCode = app.Run();
        return result == 0 ? exitCode : result;
    }
    private sealed class PreviewPrinter : LanTrans.IPrintBackend {
        internal sealed class Submission { internal string Image, Quality; internal bool Rotate; }
        internal readonly List<Submission> Submissions = new List<Submission>();
        public LanTrans.NativePhotoPrinter.PrintResult Submit(string image, LanTrans.PhotoPrintProfile profile, bool autoRotate, Action<int> started) {
            lock (Submissions) Submissions.Add(new Submission { Image=image, Quality=profile.Name, Rotate=autoRotate });
            if (started != null) started(91);
            return new LanTrans.NativePhotoPrinter.PrintResult { JobId=91, Printer=profile.Printer };
        }
        public List<LanTrans.PrinterJob> Queue(string printer) { return new List<LanTrans.PrinterJob>(); }
        internal int Count { get { lock (Submissions) return Submissions.Count; } }
    }
    private static void BindFixtureProfile(LanTrans.RemotePrintService service, string quality) {
        byte[] mode = new byte[220]; BitConverter.GetBytes((ushort)220).CopyTo(mode,68); BitConverter.GetBytes((uint)0x101).CopyTo(mode,72); mode[76]=1; mode[86]=1;
        new LanTrans.PhotoPrintProfile { Printer="测试打印机", Driver="测试驱动", DriverVersion="1", Machine=LanTrans.PhotoPrintProfile.MachineKey(), Name=quality, Mode=mode }.Save(service.BindingPath(quality));
    }
    private static DispatcherTimer SelectPreviewPrint(Window viewer, string title, bool confirm, string quality, bool rotate, Action<Window> inspect, Action<Exception> onError) {
        var timer = new DispatcherTimer { Interval=TimeSpan.FromMilliseconds(80) };
        timer.Tick += delegate {
            var dialog = Application.Current.Windows.Cast<Window>().FirstOrDefault(w => w.Title==title && w.IsVisible);
            if (dialog == null) return;
            timer.Stop();
            try {
                if (dialog.Owner != viewer) throw new Exception("Print options must belong to the image viewer.");
                if (inspect != null) inspect(dialog);
                var panel = (StackPanel)dialog.Content; var choices = panel.Children.OfType<Grid>().Single();
                if (quality != null) choices.Children.OfType<RadioButton>().Single(r => r.Content.ToString()==quality).IsChecked=true;
                choices.Children.OfType<RadioButton>().Single(r => r.Content.ToString()==(rotate ? "是" : "否")).IsChecked=true;
                var buttons=panel.Children.OfType<StackPanel>().Single().Children.OfType<Button>().ToList();
                buttons[confirm ? 1 : 0].RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
            } catch (Exception error) { onError(error); dialog.Close(); }
        };
        timer.Start(); return timer;
    }
    private static async Task VerifyPreviewPrinting(LanTrans.Shell shell, Window window, string screenshotPath) {
        var flags = BindingFlags.Instance | BindingFlags.NonPublic;
        var type = typeof(LanTrans.Shell);
        var history = (Dictionary<string,XElement>)type.GetField("history",flags).GetValue(shell);
        var contacts = (Dictionary<string,LanTrans.Contact>)type.GetField("contacts",flags).GetValue(shell);
        var images = (LanTrans.ImageStore)type.GetField("images",flags).GetValue(shell);
        var serviceField = type.GetField("remotePrint",flags); var backendField = type.GetField("printBackend",flags);
        var oldService = (LanTrans.RemotePrintService)serviceField.GetValue(shell); var oldBackend = (LanTrans.IPrintBackend)backendField.GetValue(shell);
        var selectedField = type.GetField("selectedId",flags); var oldSelected = selectedField.GetValue(shell);
        var fake = new PreviewPrinter(); var wire = new List<KeyValuePair<string,XElement>>();
        var wireGate = new TaskCompletionSource<int>(); bool holdWire = false;
        string storage = (string)type.GetField("storage",flags).GetValue(shell);
        string peer = "device-" + new string('3',64), other = "device-" + new string('4',64);
        string sentId = "s-501-" + peer, incomingId = "r-" + peer + "-502";
        string directory = images.NewDirectory("preview-print-tests"), path = Path.Combine(directory,"sample.png");
        using (var image = new System.Drawing.Bitmap(600,260)) {
            using (var graphics=System.Drawing.Graphics.FromImage(image)) {
                graphics.Clear(System.Drawing.Color.FromArgb(218,235,242));
                using (var brush=new System.Drawing.SolidBrush(System.Drawing.Color.FromArgb(40,129,118))) graphics.FillEllipse(brush,210,40,180,180);
            }
            image.Save(path,System.Drawing.Imaging.ImageFormat.Png);
        }
        var imageSource = LanTrans.ImageStore.Load(path,360);
        var sent = new XElement("message",new XAttribute("id",sentId),new XAttribute("peer",peer),new XAttribute("direction","out"),new XAttribute("kind","image"),new XAttribute("transfer","complete"),new XAttribute("imagePath",path),new XAttribute("imageState","ready"),new XAttribute("time",1800000000),new XElement("body",""),new XElement("files","sample.png"));
        var incoming = new XElement(sent); incoming.SetAttributeValue("id",incomingId); incoming.SetAttributeValue("direction","in");
        var service = new LanTrans.RemotePrintService(Path.Combine(Path.GetDirectoryName(storage),"preview-print-fixture-"+Guid.NewGuid().ToString("N")), images, fake,
            (remote,packet)=>null, (remote,packet,file)=>{}, (remote,xml,file)=>{ wire.Add(new KeyValuePair<string,XElement>(remote,new XElement(xml))); return holdWire ? wireGate.Task : Task.FromResult(0); });
        service.Enabled=true;
        var recipient = new LanTrans.Contact { Id=peer, Name="图片接收方", Online=true, PrintImages=true, PrintProtocol=true };
        var otherContact = new LanTrans.Contact { Id=other, Name="另一个联系人", Online=true, PrintImages=true, PrintProtocol=true };
        var viewers = new List<Window>();
        try {
            serviceField.SetValue(shell,service); backendField.SetValue(shell,fake); history[sentId]=sent; history[incomingId]=incoming; contacts[peer]=recipient; contacts[other]=otherContact;
            selectedField.SetValue(shell,other);
            var create=type.GetMethod("CreateImageWindow",flags);
            var viewer=(Window)create.Invoke(shell,new object[] { path,imageSource,sent }); viewers.Add(viewer); viewer.Show();
            await viewer.Dispatcher.InvokeAsync(new Action(() => viewer.UpdateLayout()),DispatcherPriority.ApplicationIdle);
            var print=(Button)viewer.FindName("PrintImageButton"); var save=(Button)viewer.FindName("SaveImageButton"); var actions=(StackPanel)print.Parent;
            if (!print.IsEnabled || actions.Children.IndexOf(print)+1!=actions.Children.IndexOf(save) || !(print.Content is Image) || !Object.ReferenceEquals(((Image)print.Content).Source,LanTrans.RuntimeAssets.PrintIcon())) throw new Exception("Sent image preview must put the supplied remote print icon immediately before Save.");
            Render(viewer,Path.Combine(Path.GetDirectoryName(screenshotPath),"ui-preview-sent-print.png"));
            recipient.Online=false; for(int attempt=0;attempt<100 && print.IsEnabled;attempt++)await Task.Delay(30);
            if(print.IsEnabled)throw new Exception("An offline recipient must disable remote preview printing.");
            recipient.Online=true; for(int attempt=0;attempt<100 && !print.IsEnabled;attempt++)await Task.Delay(30);
            if(!print.IsEnabled)throw new Exception("Remote preview printing must become available when the recipient comes back online.");
            string dialogError=null; bool saw=false;
            Action<Window> inspect=dialog=>{ saw=true; var text=((StackPanel)dialog.Content).Children.OfType<TextBlock>().First().Text; if (!text.Contains("图片接收方") || text.Contains("另一个联系人")) throw new Exception("Preview targeted the selected chat rather than the image's original recipient."); if (!(bool)type.GetField("choosingPrint",flags).GetValue(shell) || !(bool)type.GetMethod("HasUpdateDraft",flags).Invoke(shell,null) || service.AllowSubmission) throw new Exception("Choosing print parameters must defer updates and local queue submissions."); };
            var dialogTimer=SelectPreviewPrint(viewer,"请求图片打印",false,"高质量",false,inspect,e=>dialogError=e.ToString());
            print.RaiseEvent(new RoutedEventArgs(Button.ClickEvent)); dialogTimer.Stop();
            if (!saw || dialogError!=null || wire.Count!=0 || service.Latest(sentId)!=null || fake.Count!=0) throw new Exception("Cancel must not create a remote or local print task: "+dialogError);

            // If the contact goes offline while the modal dialog is open, confirmation
            // must be rejected before any request is created.
            dialogError=null; saw=false;
            dialogTimer=SelectPreviewPrint(viewer,"请求图片打印",true,"标准",true,d=>{inspect(d);recipient.Online=false;},e=>dialogError=e.ToString());
            var request=(Task<bool>)type.GetMethod("RequestRemoteImagePrint",flags).Invoke(shell,new object[] { sent,viewer });
            bool refused=false; try { await request; } catch (IOException) { refused=true; }
            dialogTimer.Stop(); recipient.Online=true;
            if (!saw || dialogError!=null || !refused || wire.Count!=0 || service.Latest(sentId)!=null) throw new Exception("A stale offline recipient must not receive a print request: "+dialogError);

            string replacement=Path.Combine(images.NewDirectory("preview-print-replacement"),"replacement.png");File.Copy(path,replacement);
            dialogError=null;saw=false;
            dialogTimer=SelectPreviewPrint(viewer,"请求图片打印",true,"标准",true,d=>{inspect(d);var updated=new XElement(sent);updated.SetAttributeValue("imagePath",replacement);history[sentId]=updated;},e=>dialogError=e.ToString());
            request=(Task<bool>)type.GetMethod("RequestRemoteImagePrint",flags).Invoke(shell,new object[] { sent,viewer });
            bool changedRefused=false;try {await request;}catch(IOException){changedRefused=true;}finally {history[sentId]=sent;}
            dialogTimer.Stop();
            if(!saw || dialogError!=null || !changedRefused || wire.Count!=0 || service.Latest(sentId)!=null)throw new Exception("A changed original image must be reopened before requesting print: "+dialogError);
            for(int attempt=0;attempt<100 && !print.IsEnabled;attempt++)await Task.Delay(30);
            if(!print.IsEnabled)throw new Exception("Restoring the original image must re-enable preview printing.");

            dialogError=null; saw=false;
            holdWire=true;
            dialogTimer=SelectPreviewPrint(viewer,"请求图片打印",true,"高质量",false,inspect,e=>dialogError=e.ToString());
            print.RaiseEvent(new RoutedEventArgs(Button.ClickEvent)); dialogTimer.Stop();
            for(int attempt=0;attempt<150 && wire.Count==0;attempt++) await Task.Delay(20);
            if (!saw || dialogError!=null || wire.Count!=1 || wire[0].Key!=peer || (string)wire[0].Value.Attribute("packet")!="501" || (string)wire[0].Value.Attribute("quality")!="high" || (string)wire[0].Value.Attribute("rotate")!="0" || fake.Count!=0) throw new Exception("Sent image preview must create exactly one remote request with its selected parameters: "+dialogError);
            if((int)type.GetField("requestingPrint",flags).GetValue(shell)!=1 || !(bool)type.GetMethod("HasUpdateDraft",flags).Invoke(shell,null))throw new Exception("An in-flight remote print request must defer automatic updates.");
            holdWire=false;wireGate.TrySetResult(0);
            for(int attempt=0;attempt<100 && (int)type.GetField("requestingPrint",flags).GetValue(shell)!=0;attempt++)await Task.Delay(20);
            if((int)type.GetField("requestingPrint",flags).GetValue(shell)!=0)throw new Exception("Remote request guard was not released.");
            var job=service.Latest(sentId); if(job==null || job.MessageId!=sentId || job.Peer!=peer || job.AutoRotate) throw new Exception("Remote task must stay attached to the original message and recipient.");
            await Task.Delay(1100);
            if(print.IsEnabled)throw new Exception("Preview must disable duplicate requests while the task is active.");
            dialogTimer=SelectPreviewPrint(viewer,"请求图片打印",false,null,true,null,e=>dialogError=e.ToString());
            bool duplicateRefused=false;try {await (Task<bool>)type.GetMethod("RequestRemoteImagePrint",flags).Invoke(shell,new object[] {sent,viewer});} catch(IOException) {duplicateRefused=true;}
            dialogTimer.Stop();if(!duplicateRefused||wire.Count!=1)throw new Exception("An active preview print task must not be submitted a second time.");
            viewer.Close();

            // Received-image local printing shares the same choices but uses this
            // machine's selected profile. A fake backend guarantees no paper is used.
            var local=(Window)create.Invoke(shell,new object[] { path,imageSource,incoming }); viewers.Add(local); local.Show();
            await local.Dispatcher.InvokeAsync(new Action(() => local.UpdateLayout()),DispatcherPriority.ApplicationIdle);
            var localPrint=(Button)local.FindName("PrintImageButton"); var localSave=(Button)local.FindName("SaveImageButton"); var localActions=(StackPanel)localPrint.Parent;
            if(localPrint.IsEnabled || !localPrint.ToolTip.ToString().Contains("绑定"))throw new Exception("An old MVP preset must not silently enable current local preview printing.");
            BindFixtureProfile(service,"standard"); BindFixtureProfile(service,"high");
            for(int attempt=0;attempt<100 && !localPrint.IsEnabled;attempt++)await Task.Delay(30);
            if(!localPrint.IsEnabled || localActions.Children.IndexOf(localPrint)+1!=localActions.Children.IndexOf(localSave))throw new Exception("Received image preview needs a local print icon before Save.");
            Render(local,Path.Combine(Path.GetDirectoryName(screenshotPath),"ui-preview-local-print.png"));
            var printingFlag=type.GetField("printingImage",flags);printingFlag.SetValue(shell,true);
            try { localPrint.RaiseEvent(new RoutedEventArgs(Button.ClickEvent));if(!(bool)printingFlag.GetValue(shell)||fake.Count!=0)throw new Exception("A concurrent preview must not clear another print's active guard."); }
            finally {printingFlag.SetValue(shell,false);}
            for(int attempt=0;attempt<100 && !localPrint.IsEnabled;attempt++)await Task.Delay(30);
            dialogError=null; saw=false;
            dialogTimer=SelectPreviewPrint(local,"图片打印",false,"高质量",false,d=>saw=true,e=>dialogError=e.ToString());
            localPrint.RaiseEvent(new RoutedEventArgs(Button.ClickEvent)); dialogTimer.Stop();
            if(!saw || dialogError!=null || fake.Count!=0)throw new Exception("Cancel must not send a local print job: "+dialogError);
            dialogError=null;saw=false;
            dialogTimer=SelectPreviewPrint(local,"图片打印",true,"高质量",false,d=>saw=true,e=>dialogError=e.ToString());
            localPrint.RaiseEvent(new RoutedEventArgs(Button.ClickEvent)); dialogTimer.Stop();
            for(int attempt=0;attempt<150 && fake.Count==0;attempt++)await Task.Delay(20);
            if(!saw || dialogError!=null || fake.Count!=1)throw new Exception("Confirmed local print did not submit exactly once: "+dialogError);
            PreviewPrinter.Submission submission;lock(fake.Submissions) submission=fake.Submissions[0];
            if(submission.Quality!="high" || submission.Rotate || submission.Image!=path)throw new Exception("Local printing must use the selected bound profile, orientation and original image.");
            for(int attempt=0;attempt<100 && (bool)type.GetField("printingImage",flags).GetValue(shell);attempt++)await Task.Delay(20);
            if((bool)type.GetField("printingImage",flags).GetValue(shell) || localPrint.IsEnabled)throw new Exception("Local preview must finish and avoid an accidental second submission.");
            local.Close();

            var localStandard=(Window)create.Invoke(shell,new object[] { path,imageSource,incoming }); viewers.Add(localStandard);localStandard.Show();
            var standardPrint=(Button)localStandard.FindName("PrintImageButton");dialogError=null;saw=false;
            dialogTimer=SelectPreviewPrint(localStandard,"图片打印",true,"标准",true,d=>saw=true,e=>dialogError=e.ToString());
            standardPrint.RaiseEvent(new RoutedEventArgs(Button.ClickEvent));dialogTimer.Stop();
            for(int attempt=0;attempt<150 && fake.Count<2;attempt++)await Task.Delay(20);
            if(!saw || dialogError!=null || fake.Count!=2)throw new Exception("Standard local print was not submitted exactly once: "+dialogError);
            lock(fake.Submissions) submission=fake.Submissions[1];
            if(submission.Quality!="standard" || !submission.Rotate || submission.Image!=path || wire.Count!=1)throw new Exception("Standard local printing must apply its own profile and rotation without a remote request.");
            for(int attempt=0;attempt<100 && (bool)type.GetField("printingImage",flags).GetValue(shell);attempt++)await Task.Delay(20);
            if((bool)type.GetField("printingImage",flags).GetValue(shell))throw new Exception("Standard local print did not finish.");
            localStandard.Close();

            File.Delete(service.BindingPath("standard"));
            var highOnly=(Window)create.Invoke(shell,new object[] { path,imageSource,incoming }); viewers.Add(highOnly); highOnly.Show();
            dialogError=null;saw=false;
            dialogTimer=SelectPreviewPrint(highOnly,"图片打印",false,null,true,d=>{saw=true; var radios=((StackPanel)d.Content).Children.OfType<Grid>().Single().Children.OfType<RadioButton>().ToList(); if(radios.Single(r=>r.Content.ToString()=="标准").IsEnabled || radios.Single(r=>r.Content.ToString()=="高质量").IsChecked!=true)throw new Exception("Only the bound high quality may be selected.");},e=>dialogError=e.ToString());
            ((Button)highOnly.FindName("PrintImageButton")).RaiseEvent(new RoutedEventArgs(Button.ClickEvent)); dialogTimer.Stop();
            if(!saw || dialogError!=null || fake.Count!=2)throw new Exception("Profile selection and cancellation regressed: "+dialogError);
            highOnly.Close();
            Console.WriteLine("PASS preview print icon and position, modal cancellation, original-recipient routing, stale-peer protection, selected quality/rotation, duplicate prevention and local fake backend");
        } finally {
            wireGate.TrySetResult(0);
            foreach(var viewer in viewers) if(viewer.IsVisible) viewer.Close();
            serviceField.SetValue(shell,oldService); backendField.SetValue(shell,oldBackend);
            selectedField.SetValue(shell,oldSelected);
            history.Remove(sentId); history.Remove(incomingId); contacts.Remove(peer); contacts.Remove(other);
        }
    }
    private static async Task VerifyPrintingUi(LanTrans.Shell shell, Window window, string screenshotPath) {
        var flags = BindingFlags.Instance | BindingFlags.NonPublic;
        var contacts = (Dictionary<string, LanTrans.Contact>)typeof(LanTrans.Shell).GetField("contacts", flags).GetValue(shell);
        string peer = "device-" + new string('e', 64);
        var contact = new LanTrans.Contact { Id = peer, Name = "测试打印接收机", Online = true, PrintImages = true, PrintProtocol = true };
        contacts[peer] = contact;
        if (String.IsNullOrEmpty(contact.PrintBadge) || !contact.Details.Contains("可接收图片打印")) throw new Exception("Printer capability must be visible on the contact.");
        var node = new XElement("message", new XAttribute("id", "s-123-" + peer), new XAttribute("peer", peer), new XAttribute("direction", "out"), new XAttribute("transfer", "complete"));
        var method = typeof(LanTrans.Shell).GetMethod("RemotePrintButton", flags);
        var action = (Button)method.Invoke(shell, new object[] { node });
        if (action == null || !action.IsEnabled || !(action.Content is Image) || !Object.ReferenceEquals(((Image)action.Content).Source,contact.PrintIcon)) throw new Exception("Contact and print button must use the same supplied icon.");
        node.SetAttributeValue("transfer", "sending");
        if (((Button)method.Invoke(shell, new object[] { node })).IsEnabled) throw new Exception("Unfinished transfer must not allow printing.");
        node.SetAttributeValue("transfer", "complete"); contact.Online = false;
        if (!String.IsNullOrEmpty(contact.PrintBadge) || method.Invoke(shell, new object[] { node }) != null) throw new Exception("Offline contacts must not advertise printing.");
        foreach (string tier in new[] { "standard", "high" }) {
            string error = null;
            var timer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(80) };
            timer.Tick += delegate {
                var dialog = Application.Current.Windows.Cast<Window>().FirstOrDefault(w => w.Title == "请求图片打印");
                if (dialog == null) return;
                timer.Stop();
                try {
                    var panel=(StackPanel)dialog.Content;
                    if(Math.Abs(FrameHeight(dialog)-FrameHeight(window))>2)throw new Exception("Print dialog caption must match main window frame height");
                    var choices=panel.Children.OfType<Grid>().Single(); var radios=choices.Children.OfType<RadioButton>().ToList();
                    radios.Single(b => b.Content.ToString() == (tier == "high" ? "高质量" : "标准")).IsChecked = true;
                    if(radios.Single(b=>b.Content.ToString()=="是").IsChecked!=true) throw new Exception("Auto rotation must default to yes");
                    radios.Single(b=>b.Content.ToString()=="否").IsChecked=(tier=="high");
                    var actions=panel.Children.OfType<StackPanel>().Single();var buttons=actions.Children.OfType<Button>().ToList();
                    if(dialog.WindowStyle!=WindowStyle.SingleBorderWindow || dialog.Icon==null || buttons[0].Width!=buttons[1].Width || buttons[0].Height!=buttons[1].Height || Grid.GetColumn(radios[0])!=Grid.GetColumn(radios[2]) || Grid.GetColumn(radios[1])!=Grid.GetColumn(radios[3])) throw new Exception("Print dialog title, button or radio alignment regression");
                    Render(dialog,Path.Combine(Path.GetDirectoryName(screenshotPath),"ui-print-dialog.png"));
                    buttons.Last().RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
                } catch (Exception e) { error = e.ToString(); dialog.Close(); }
            };
            timer.Start();
            object chosen = typeof(LanTrans.Shell).GetMethod("ChoosePrintParameters", flags).Invoke(shell, new object[] { window, "测试接收机", true, true });
            timer.Stop(); if (error != null || chosen==null || (string)chosen.GetType().GetField("Quality",flags).GetValue(chosen)!=tier || (bool)chosen.GetType().GetField("AutoRotate",flags).GetValue(chosen)!=(tier=="standard")) throw new Exception("Print choices not preserved: " + error);
            await Task.Delay(20);
        }
        var chooserTimer=new DispatcherTimer { Interval=TimeSpan.FromMilliseconds(100) }; string chooserError=null;
        chooserTimer.Tick+=delegate {
            var chooser=Application.Current.Windows.Cast<Window>().FirstOrDefault(w=>w.Title=="指定高质量图片打印预设");if(chooser==null)return; chooserTimer.Stop();
            try { if(chooser.WindowStyle!=WindowStyle.SingleBorderWindow||chooser.Icon==null||chooser.SizeToContent!=SizeToContent.Height||Math.Abs(FrameHeight(chooser)-FrameHeight(window))>2)throw new Exception("Preset dialog must match the main window titlebar height");
                Render(chooser,Path.Combine(Path.GetDirectoryName(screenshotPath),"ui-print-binding.png"));
                var actions=((StackPanel)chooser.Content).Children.OfType<StackPanel>().Single();actions.Children.OfType<Button>().First().RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
            } catch(Exception ex){chooserError=ex.ToString();chooser.Close();}
        };
        chooserTimer.Start();typeof(LanTrans.Shell).GetMethod("ChoosePrintBinding",flags).Invoke(shell,new object[]{window,"high"});chooserTimer.Stop();if(chooserError!=null)throw new Exception(chooserError);
        contacts.Remove(peer);
    }
    private static async Task VerifyIdentityHistory(LanTrans.Shell shell, Window window, LanTrans.NativeEngine engine) {
        var settingsType = typeof(LanTrans.Shell);
        var flags = BindingFlags.Instance | BindingFlags.NonPublic;
        var apply = settingsType.GetMethod("ApplyState", flags);
        var contacts = (Dictionary<string, LanTrans.Contact>)settingsType.GetField("contacts", flags).GetValue(shell);
        var history = (Dictionary<string, XElement>)settingsType.GetField("history", flags).GetValue(shell);
        string first = "device-" + new string('a', 64), second = "device-" + new string('b', 64);
        string local = (string)(await engine.Snapshot()).Attribute("deviceId");
        var state = new XElement("state", new XAttribute("deviceId", local), new XElement("hosts",
            new XElement("host", new XAttribute("id", first), new XAttribute("name", "Administrator"), new XAttribute("address", "192.168.1.20"), new XAttribute("machine", "SAME"), new XAttribute("online", 1)),
            new XElement("host", new XAttribute("id", second), new XAttribute("name", "Administrator"), new XAttribute("address", "192.168.1.20"), new XAttribute("machine", "SAME"), new XAttribute("online", 1))),
            new XElement("messages", new XElement("message", new XAttribute("id", "history-first"), new XAttribute("peer", first), new XAttribute("name", "Administrator"), new XAttribute("direction", "in"), new XAttribute("time", "1800000000"), new XElement("body", "only first"), new XElement("files", "")),
            new XElement("message", new XAttribute("id", "history-second"), new XAttribute("peer", second), new XAttribute("name", "Administrator"), new XAttribute("direction", "in"), new XAttribute("time", "1800000001"), new XElement("body", "only second"), new XElement("files", ""))));
        var preferences = (LanTrans.Preferences)settingsType.GetField("preferences", flags).GetValue(shell);
        preferences.MessageNotifications = false;
        apply.Invoke(shell, new object[] { state });
        if (!contacts.ContainsKey(first) || !contacts.ContainsKey(second) || contacts.ContainsKey(local)) throw new InvalidOperationException("Machine identities must not be merged by IP/name or include self.");
        var list = (ListBox)window.FindName("ContactList");
        list.SelectedItem = contacts[first];
        string firstConversation = String.Join("", ((StackPanel)window.FindName("MessagePanel")).Children.Cast<FrameworkElement>().SelectMany(DescendantText));
        if (!firstConversation.Contains("only first") || firstConversation.Contains("only second")) throw new InvalidOperationException("Different machine histories were combined.");
        state.Element("hosts").Element("host").SetAttributeValue("address", "192.168.1.99");
        state.Element("hosts").Element("host").SetAttributeValue("name", "Renamed");
        apply.Invoke(shell, new object[] { state });
        if (contacts[first].Address != "192.168.1.99" || contacts[first].Name != "Renamed" || ((LanTrans.Contact)list.SelectedItem).Id != first)
            throw new InvalidOperationException("Address/name changes must preserve selection and history identity.");
        list.SelectedItem = contacts[second];
        string secondConversation = String.Join("", ((StackPanel)window.FindName("MessagePanel")).Children.Cast<FrameworkElement>().SelectMany(DescendantText));
        if (!secondConversation.Contains("only second") || secondConversation.Contains("only first")) throw new InvalidOperationException("Conversation switching crossed device identities.");
        string storage = (string)settingsType.GetField("storage", flags).GetValue(shell);
        var old = new XElement("lantrans", new XElement("contacts", new XElement("contact", new XAttribute("id", "legacy-ip-name-id"), new XAttribute("name", "Administrator"))),
            new XElement("messages", new XElement("message", new XAttribute("id", "legacy-message"), new XAttribute("peer", "legacy-ip-name-id"), new XAttribute("time", "1800000000"), new XElement("body", "must remain archived"))));
        Directory.CreateDirectory(Path.GetDirectoryName(storage)); old.Save(storage);
        contacts.Clear(); history.Clear();
        settingsType.GetMethod("LoadHistory", flags).Invoke(shell, null);
        if (contacts.Count != 0 || history.Count != 0) throw new InvalidOperationException("Legacy history must not be guessed into current device identities.");
        var archives = Directory.GetFiles(Path.GetDirectoryName(storage), "history.legacy-*.xml");
        if (!archives.Any(path => File.ReadAllText(path).Contains("must remain archived"))) throw new InvalidOperationException("Legacy history must be backed up, not discarded.");
        apply.Invoke(shell, new object[] { state });
        settingsType.GetMethod("SaveHistory", flags).Invoke(shell, null);
        contacts.Clear(); history.Clear();
        settingsType.GetMethod("LoadHistory", flags).Invoke(shell, null);
        if (!contacts.ContainsKey(first) || !contacts.ContainsKey(second) || history["history-first"].Attribute("peer").Value != first || history["history-second"].Attribute("peer").Value != second)
            throw new InvalidOperationException("Device identity/history isolation must survive persistence.");
        contacts.Remove(first); contacts.Remove(second); history.Clear();
        apply.Invoke(shell, new object[] { await engine.Snapshot() });
        ((Border)window.FindName("NoticeBar")).Visibility = Visibility.Collapsed;
    }
    private static System.Collections.Generic.IEnumerable<string> DescendantText(FrameworkElement element) {
        if (element is TextBlock) yield return ((TextBlock)element).Text;
        var text = element as RichTextBox;
        if (text != null) yield return new TextRange(text.Document.ContentStart, text.Document.ContentEnd).Text;
        if (element is Panel) foreach (FrameworkElement child in ((Panel)element).Children) foreach (string value in DescendantText(child)) yield return value;
        if (element is Border && ((Border)element).Child is FrameworkElement) foreach (string value in DescendantText((FrameworkElement)((Border)element).Child)) yield return value;
    }
    private static void VerifyAssets(string screenshot) {
        if (!LanTrans.RuntimeAssets.FrameworkAvailable()) throw new InvalidOperationException(".NET Framework 4.8 required.");
        string temporary = Path.Combine(Path.GetTempPath(), "LanTrans-cache-test-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(temporary);
        try {
            string path = LanTrans.RuntimeAssets.EnsureEnginePath(temporary);
            byte[] original = File.ReadAllBytes(path);
            if (original.Length < 100000 || original[0] != 'M' || original[1] != 'Z') throw new InvalidOperationException("Embedded engine extraction failed.");
            File.WriteAllText(path, "corrupt cache");
            if (LanTrans.RuntimeAssets.EnsureEnginePath(temporary) != path || !File.ReadAllBytes(path).SequenceEqual(original))
                throw new InvalidOperationException("Corrupted engine cache must be repaired.");
            File.Delete(path);
            var copies = Enumerable.Range(0, 6).Select(index => Task.Run(() => LanTrans.RuntimeAssets.EnsureEnginePath(temporary))).ToArray();
            Task.WaitAll(copies);
            if (copies.Any(copy => copy.Result != path) || !File.ReadAllBytes(path).SequenceEqual(original))
                throw new InvalidOperationException("Concurrent extraction must be atomic and content-addressed.");
        } finally { Directory.Delete(temporary, true); }
        foreach (string name in new[] { "IPMSG-LICENSE.txt", "THIRD-PARTY-NOTICES.txt", "README.zh-CN.md" })
            if (LanTrans.RuntimeAssets.ReadText(name).Length < 100) throw new InvalidOperationException("License and documentation must be embedded.");
        File.WriteAllText(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "LanTrans.Engine.dll"), "Invalid adjacent DLL must never be loaded.");
        string enginePath = LanTrans.RuntimeAssets.EnsureEnginePath();
        File.WriteAllText(Path.Combine(Path.GetDirectoryName(screenshot), "build", "verified-engine-path.txt"), enginePath);
    }
    private static async Task VerifyProduct(LanTrans.Shell shell, Window window, LanTrans.NativeEngine engine, string screenshot) {
        if (window.Title != LanTrans.ProductVersion.Title || window.FindName("SealCheck") != null)
            throw new InvalidOperationException("Product title and composer must not contain legacy branding or sealed messages.");
        if ((string)(await engine.Snapshot()).Attribute("appVersion") != LanTrans.ProductVersion.Number) throw new InvalidOperationException("UI title and embedded engine product versions must match.");
        if (!LanTrans.Shell.UpdateSafe(new XElement("state", new XElement("messages")))) throw new InvalidOperationException("Idle applications must allow updates.");
        foreach (string transfer in new[] { "offered", "transferring" }) if (LanTrans.Shell.UpdateSafe(new XElement("state", new XElement("messages", new XElement("message", new XAttribute("transfer", transfer)))))) throw new InvalidOperationException("Attachment sessions must defer automatic updates.");
        foreach (string delivery in new[] { "queued", "negotiating", "sending" }) if (LanTrans.Shell.UpdateSafe(new XElement("state", new XElement("messages", new XElement("message", new XAttribute("delivery", delivery)))))) throw new InvalidOperationException("Pending sends must defer automatic updates.");
        if (window.Icon == null || new LanTrans.RuntimeAssets.DialogOwner(window).Handle != new System.Windows.Interop.WindowInteropHelper(window).Handle)
            throw new InvalidOperationException("The main window and native folder dialogs must use our branded window as owner.");
        using (var icon = LanTrans.RuntimeAssets.TrayIcon()) {
            if (icon.Width != System.Windows.Forms.SystemInformation.SmallIconSize.Width) throw new InvalidOperationException("Tray icon must be loaded from our embedded multi-size icon. Actual=" + icon.Width + ", requested=" + System.Windows.Forms.SystemInformation.SmallIconSize.Width);
        }
        string expectedEngine = LanTrans.RuntimeAssets.EnsureEnginePath();
        if (!Process.GetCurrentProcess().Modules.Cast<ProcessModule>().Any(module => String.Equals(module.FileName, expectedEngine, StringComparison.OrdinalIgnoreCase)))
            throw new InvalidOperationException("The engine must be loaded from its verified cache, not beside the EXE.");
        var about = (Window)typeof(LanTrans.Shell).GetMethod("CreateAboutWindow", BindingFlags.Instance | BindingFlags.NonPublic).Invoke(shell, new object[] { window });
        if (about.Icon == null) throw new InvalidOperationException("About window must have our own icon.");
        if (((TabControl)about.Content).Items.Count != 3) throw new InvalidOperationException("Embedded licenses must be accessible in the application.");
        about.Close();
        var defaults = new LanTrans.Preferences();
        if (!defaults.CloseToTray || !defaults.MessageNotifications || !defaults.TransferNotifications || defaults.NotificationMode != 0 || defaults.ShowPreview || defaults.PlaySound || !defaults.AskDirectory)
            throw new InvalidOperationException("Defaults must be privacy-preserving and non-intrusive.");
        if (!defaults.ShouldNotify(false, false) || !defaults.ShouldNotify(false, true) || !defaults.ShouldNotify(true, true))
            throw new InvalidOperationException("Notification routing failed.");
        defaults.MessageNotifications = false; defaults.TransferNotifications = false;
        if (defaults.ShouldNotify(false, false) || defaults.ShouldNotify(true, false)) throw new InvalidOperationException("Notification switches must be independent and respected.");
        string temporary = Path.Combine(Path.GetTempPath(), "LanTrans-settings-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(temporary);
        string preferencesPath = Path.Combine(temporary, "settings.xml");
        try {
            defaults.DisplayName = "自己的设置"; defaults.NotificationMode = 2; defaults.ShowPreview = true; defaults.AskDirectory = false; defaults.ReceiveDirectory = temporary;
            defaults.Save(preferencesPath);
            var restored = LanTrans.Preferences.Load(preferencesPath);
            if (restored.DisplayName != defaults.DisplayName || restored.NotificationMode != 2 || !restored.ShowPreview || restored.MessageNotifications || restored.TransferNotifications || restored.AskDirectory || restored.ReceiveDirectory != temporary)
                throw new InvalidOperationException("Own settings must survive reload.");
            restored.CloseToTray = false; restored.Save(preferencesPath);
            if (LanTrans.Preferences.Load(preferencesPath).CloseToTray) throw new InvalidOperationException("Settings must support atomic replacement.");
            var dialog = (Window)typeof(LanTrans.Shell).GetMethod("CreateSettingsWindow", BindingFlags.Instance | BindingFlags.NonPublic).Invoke(shell, null);
            if (dialog.Icon == null) throw new InvalidOperationException("Settings window must have our own icon.");
            if (dialog.FindName("PrintEnabledOption") == null || dialog.FindName("BindHighPrintButton") == null || dialog.FindName("BindStandardPrintButton") == null)
                throw new InvalidOperationException("Printing settings need the capability checkbox and both preset binding buttons.");
            var settingsTabs=(TabControl)dialog.FindName("SettingsTabs");
            if(settingsTabs==null || !settingsTabs.Items.Cast<TabItem>().Select(t=>t.Header.ToString()).SequenceEqual(new[]{"基本","通知","文件接收","打印","其他"})) throw new InvalidOperationException("Settings must expose the horizontal category tabs.");
            dialog.Show();
            await dialog.Dispatcher.InvokeAsync(new Action(() => dialog.UpdateLayout()), DispatcherPriority.ApplicationIdle);
            for(int i=0;i<settingsTabs.Items.Count;i++) {
                settingsTabs.SelectedIndex=i;await dialog.Dispatcher.InvokeAsync(new Action(()=>dialog.UpdateLayout()),DispatcherPriority.ApplicationIdle);
                var tab=(TabItem)settingsTabs.Items[i];var surface=(Border)tab.Template.FindName("TabSurface",tab);
                if(surface==null||surface.CornerRadius.TopLeft!=7||surface.CornerRadius.TopRight!=7||surface.CornerRadius.BottomLeft!=7||surface.CornerRadius.BottomRight!=7)throw new Exception("All four selected tab corners must be rounded.");
                var bmp=new RenderTargetBitmap((int)Math.Ceiling(tab.ActualWidth),(int)Math.Ceiling(tab.ActualHeight),96,96,PixelFormats.Pbgra32);bmp.Render(tab);
                var pixels=new byte[bmp.PixelWidth*bmp.PixelHeight*4];bmp.CopyPixels(pixels,bmp.PixelWidth*4,0);
                if(pixels[3]>=240 || pixels[(bmp.PixelWidth-1)*4+3]>=240 || pixels[((bmp.PixelHeight-1)*bmp.PixelWidth)*4+3]>=240 || pixels[((bmp.PixelHeight*bmp.PixelWidth)-1)*4+3]>=240) throw new Exception("Selected tab corner has been clipped or squared: "+tab.Header);
            }
            var displayInput=(TextBox)dialog.FindName("DisplayNameInput");string originalName=displayInput.Text;
            displayInput.Text="选项卡草稿";settingsTabs.SelectedIndex=3;
            await dialog.Dispatcher.InvokeAsync(new Action(() => dialog.UpdateLayout()), DispatcherPriority.ApplicationIdle);
            if(!((CheckBox)dialog.FindName("PrintEnabledOption")).IsVisible || !((Button)dialog.FindName("BindHighPrintButton")).IsVisible) throw new InvalidOperationException("Print settings must be visible when the print tab is selected.");
            Render(dialog,Path.Combine(Path.GetDirectoryName(screenshot),"ui-settings-print.png"));
            settingsTabs.SelectedIndex=0;await dialog.Dispatcher.InvokeAsync(new Action(() => dialog.UpdateLayout()), DispatcherPriority.ApplicationIdle);
            if(displayInput.Text!="选项卡草稿")throw new InvalidOperationException("Switching tabs must retain unsaved edits.");displayInput.Text=originalName;
            Render(dialog, Path.Combine(Path.GetDirectoryName(screenshot), "ui-settings.png"));
            dialog.Height = dialog.MinHeight;
            await dialog.Dispatcher.InvokeAsync(new Action(() => dialog.UpdateLayout()), DispatcherPriority.ApplicationIdle);
            var saveButton = (Button)dialog.FindName("SaveSettingsButton");
            var dialogRoot = (FrameworkElement)dialog.Content;
            if (saveButton.TranslatePoint(new Point(0, saveButton.ActualHeight), dialogRoot).Y > dialogRoot.ActualHeight)
                throw new InvalidOperationException("Settings save must remain visible at minimum height.");
            ((TextBox)dialog.FindName("DisplayNameInput")).Text = "";
            saveButton.RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
            if (!dialog.IsVisible || String.IsNullOrEmpty(((TextBlock)dialog.FindName("SettingsError")).Text))
                throw new InvalidOperationException("Invalid settings must report validation errors without closing.");
            ((TextBox)dialog.FindName("DisplayNameInput")).Text = "自己的设置";
            ((TextBox)dialog.FindName("ReceiveDirectoryInput")).Text = temporary;
            ((Button)dialog.FindName("SaveSettingsButton")).RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
            for (int attempt = 0; attempt < 50 && dialog.IsVisible; attempt++) await Task.Delay(40);
            if (dialog.IsVisible) throw new InvalidOperationException("Settings save did not complete: " + ((TextBlock)dialog.FindName("SettingsError")).Text);
            if ((string)(await engine.Snapshot()).Attribute("nick") != "自己的设置") throw new InvalidOperationException("Display name was not applied to native engine.");
        } finally { Directory.Delete(temporary, true); }
        var visited = new List<Uri>();
        var text = LanTrans.MessageText.Create("中文链接 https://example.com/path?q=中文。第二个 http://localhost:8080/a；不要运行 file:///C:/test.exe javascript:alert(1) powershell:bad", visited.Add);
        var links = text.Document.Blocks.OfType<Paragraph>().SelectMany(paragraph => paragraph.Inlines.OfType<Hyperlink>()).ToList();
        if (links.Count != 2 || visited.Count != 0) throw new InvalidOperationException("Only HTTP(S) should become links; rendering must not launch anything.");
        foreach (var link in links) link.RaiseEvent(new RequestNavigateEventArgs(link.NavigateUri, null) { RoutedEvent = Hyperlink.RequestNavigateEvent });
        if (visited.Count != 2) throw new InvalidOperationException("Single-click navigation must use the browser callback.");
        Uri blocked;
        foreach (string address in new[] { "file:///C:/test.exe", "javascript:alert(1)", "powershell:bad", "ftp://example.com/test", "\\\\server\\file.exe" })
            if (LanTrans.MessageText.TryWebAddress(address, out blocked)) throw new InvalidOperationException("Unsafe protocol accepted: " + address);
        var synthetic = new XElement("state", new XAttribute("nick", "测试"), new XElement("hosts", new XElement("host", new XAttribute("id", "notification-peer"), new XAttribute("name", "通知测试"), new XAttribute("online", 1))), new XElement("messages",
            new XElement("message", new XAttribute("id", "notification-test"), new XAttribute("peer", "notification-peer"), new XAttribute("name", "通知测试"), new XAttribute("direction", "in"), new XAttribute("time", "1800000000"), new XAttribute("transfer", "offered"), new XElement("body", "链接 https://example.com"), new XElement("files", "测试文件.txt"))));
        var preferences = (LanTrans.Preferences)typeof(LanTrans.Shell).GetField("preferences", BindingFlags.Instance | BindingFlags.NonPublic).GetValue(shell);
        preferences.MessageNotifications = false; preferences.TransferNotifications = false;
        var apply = typeof(LanTrans.Shell).GetMethod("ApplyState", BindingFlags.Instance | BindingFlags.NonPublic);
        apply.Invoke(shell, new object[] { synthetic });
        ((TextBox)window.FindName("SearchBox")).Text = "没有这个联系人";
        typeof(LanTrans.Shell).GetField("notificationPeer", BindingFlags.Instance | BindingFlags.NonPublic).SetValue(shell, "notification-peer");
        var tray = (System.Windows.Forms.NotifyIcon)typeof(LanTrans.Shell).GetField("tray", BindingFlags.Instance | BindingFlags.NonPublic).GetValue(shell);
        typeof(System.Windows.Forms.NotifyIcon).GetMethod("OnBalloonTipClicked", BindingFlags.Instance | BindingFlags.NonPublic).Invoke(tray, null);
        if (((LanTrans.Contact)((ListBox)window.FindName("ContactList")).SelectedItem).Id != "notification-peer")
            throw new InvalidOperationException("Clicking notification must navigate to its conversation.");
        var selectedContact = (LanTrans.Contact)((ListBox)window.FindName("ContactList")).SelectedItem;
        selectedContact.Address = "192.168.1.88"; selectedContact.Group = "192.168.1.88";
        typeof(LanTrans.Shell).GetMethod("UpdateConversation", BindingFlags.Instance | BindingFlags.NonPublic).Invoke(shell, null);
        var heading = (TextBlock)window.FindName("ConversationSubtitle");
        var header = (Border)window.FindName("ConversationHeader");
        var headerLayout = (Grid)header.Parent;
        if (Math.Abs(headerLayout.RowDefinitions[0].Height.Value - 76 * 3.0 / 5) > 0.01 || header.Padding.Top > 6) throw new InvalidOperationException("Single-line chat header must use three fifths of its original height without clipping the name.");
        if (heading.Text != "在线 · 192.168.1.88" || Grid.GetColumn(heading) != 1 || window.FindName("CapabilityLabel") != null)
            throw new InvalidOperationException("Conversation header must show status and address once at the right with no encryption badge.");
        preferences.MessageNotifications = true; preferences.NotificationMode = 0;
        window.Show(); window.Activate();
        typeof(LanTrans.Shell).GetField("notificationPeer", BindingFlags.Instance | BindingFlags.NonPublic).SetValue(shell, null);
        typeof(LanTrans.Shell).GetMethod("NotifyPeer", BindingFlags.Instance | BindingFlags.NonPublic).Invoke(shell, new object[] { "notification-peer", "通知测试", "前台窗口的新消息", false });
        if ((string)typeof(LanTrans.Shell).GetField("notificationPeer", BindingFlags.Instance | BindingFlags.NonPublic).GetValue(shell) != "notification-peer")
            throw new InvalidOperationException("New messages must request a tray balloon even while their conversation is visible.");
        var renderedMessage = (StackPanel)typeof(LanTrans.Shell).GetMethod("Message", BindingFlags.Instance | BindingFlags.NonPublic).Invoke(shell, new object[] { new XElement("message", new XAttribute("direction", "in"), new XAttribute("encrypted", "1"), new XAttribute("signed", "1"), new XElement("body", "测试")), DateTime.Now });
        string[] iconButtons = { "ImageButton", "FileButton", "FolderButton" };
        ImageSource[] addIcons = { LanTrans.RuntimeAssets.AddImageIcon(), LanTrans.RuntimeAssets.AddFileIcon(), LanTrans.RuntimeAssets.AddFolderIcon() };
        ImageSource[] typeIcons = { LanTrans.RuntimeAssets.ImageIcon(), LanTrans.RuntimeAssets.FileIcon(), LanTrans.RuntimeAssets.FolderIcon() };
        for (int i = 0; i < iconButtons.Length; i++) {
            var icon = ((Button)window.FindName(iconButtons[i])).Content as Image;
            if (icon == null || !Object.ReferenceEquals(icon.Source, addIcons[i]) || Object.ReferenceEquals(icon.Source, typeIcons[i])) throw new InvalidOperationException("Composer add icon must be separate from message type icon: " + iconButtons[i]);
        }
        if ((renderedMessage.Children.Count != 2 || !(renderedMessage.Children[0] is Border) || !((TextBlock)renderedMessage.Children[1]).Text.StartsWith("已接收 · ") || !System.Text.RegularExpressions.Regex.IsMatch(((TextBlock)renderedMessage.Children[1]).Text, @" · \d{2}:\d{2}$"))) throw new InvalidOperationException("Message status must contain delivery only, not encryption or signature details.");
        foreach (string direction in new[] { "in", "out" }) foreach (string transfer in new[] { "offered", "complete" }) {
            var mixed = XElement.Parse("<message><files>README\nphoto.PNG\nfolder.png</files><attachments><attachment name='README' type='file'/><attachment name='photo.PNG' type='file'/><attachment name='folder.png' type='folder'/></attachments></message>");
            mixed.SetAttributeValue("direction", direction); mixed.SetAttributeValue("transfer", transfer);
            var view = (StackPanel)typeof(LanTrans.Shell).GetMethod("Message", BindingFlags.Instance | BindingFlags.NonPublic).Invoke(shell, new object[] { mixed, DateTime.Now });
            var contents = (StackPanel)((Border)view.Children[0]).Child;
            var row = contents.Children.OfType<LanTrans.CompactAttachmentRow>().Single();
            var labels = (StackPanel)row.Children[0];
            ImageSource[] expected = { LanTrans.RuntimeAssets.FileIcon(), LanTrans.RuntimeAssets.ImageIcon(), LanTrans.RuntimeAssets.FolderIcon() };
            for (int index = 0; index < expected.Length; index++)
                if (!Object.ReferenceEquals(((DockPanel)labels.Children[index]).Children.OfType<Image>().Single().Source, expected[index])) throw new InvalidOperationException("Transfer card icon differs from attachment metadata: " + direction + "/" + transfer + "/" + index);
        }
        preferences.MessageNotifications = false;
        var history = (Dictionary<string, XElement>)typeof(LanTrans.Shell).GetField("history", BindingFlags.Instance | BindingFlags.NonPublic).GetValue(shell);
        await (Task)typeof(LanTrans.Shell).GetMethod("ClearHistory", BindingFlags.Instance | BindingFlags.NonPublic).Invoke(shell, null);
        apply.Invoke(shell, new object[] { synthetic });
        if (history.ContainsKey("notification-test")) throw new InvalidOperationException("Cleared messages must not reappear on the next poll.");
        var updatedMessage = new XElement(synthetic.Element("messages").Element("message"));
        updatedMessage.SetAttributeValue("id", "notification-new"); synthetic.Element("messages").Add(updatedMessage);
        apply.Invoke(shell, new object[] { synthetic });
        if (!history.ContainsKey("notification-new")) throw new InvalidOperationException("Clearing history must not suppress new messages.");
        preferences.MessageNotifications = true; preferences.NotificationMode = 1;
        window.Hide();
        synthetic.Element("messages").Element("message").SetAttributeValue("id", "popup-message");
        apply.Invoke(shell, new object[] { synthetic });
        if (!window.IsVisible || ((LanTrans.Contact)((ListBox)window.FindName("ContactList")).SelectedItem).Id != "notification-peer")
            throw new InvalidOperationException("Popup mode must restore and select the incoming conversation.");
        preferences.MessageNotifications = false;
        window.Close();
        if (window.IsVisible || !engine.IsRunning) throw new InvalidOperationException("Closing to tray must preserve the running engine.");
        typeof(LanTrans.Shell).GetMethod("Restore", BindingFlags.Instance | BindingFlags.NonPublic).Invoke(shell, null);
        await (Task)typeof(LanTrans.Shell).GetMethod("ClearHistory", BindingFlags.Instance | BindingFlags.NonPublic).Invoke(shell, null);
        apply.Invoke(shell, new object[] { await engine.Snapshot() });
    }
    private static async Task VerifyAttachments(LanTrans.Shell shell, Window window, string screenshot) {
        var root = (Grid)window.Content;
        double defaultWidth = window.Width, defaultHeight = window.Height;
        if (defaultWidth != 940 || defaultHeight != 680 || root.ColumnDefinitions[0].Width.Value != 244 || ((TextBox)window.FindName("MessageInput")).FontSize < 16)
            throw new InvalidOperationException("Main window must use the compact layout and readable text size.");
        if (root.ColumnDefinitions.Count != 2 || window.FindName("ChatsTab") != null || window.FindName("TransfersTab") != null)
            throw new InvalidOperationException("The obsolete navigation rail must be removed.");
        var settings = (Button)window.FindName("SettingsButton");
        var settingsIcon = settings.Content as Image;
        if (settingsIcon == null || !(settingsIcon.Source is DrawingImage) || System.Windows.Automation.AutomationProperties.GetName(settings) != "设置" || settings.TranslatePoint(new Point(), root).X >= root.ColumnDefinitions[0].ActualWidth)
            throw new InvalidOperationException("Settings must be in the contact panel.");
        if (((Button)window.FindName("SendButton")).Content.ToString() != "发送")
            throw new InvalidOperationException("Send must use a text-only label.");
        var contacts = (Dictionary<string, LanTrans.Contact>)typeof(LanTrans.Shell).GetField("contacts", BindingFlags.Instance | BindingFlags.NonPublic).GetValue(shell);
        string testId = "attachment-ui-" + Guid.NewGuid().ToString("N");
        var contact = new LanTrans.Contact { Id = testId, Name = "附件交互测试", Address = "127.0.0.1", Group = "测试设备", Online = true };
        contacts.Add(testId, contact);
        typeof(LanTrans.Shell).GetMethod("UpdateContacts", BindingFlags.Instance | BindingFlags.NonPublic).Invoke(shell, new object[] { true });
        ((ListBox)window.FindName("ContactList")).SelectedItem = contact;
        string directory = Path.Combine(Path.GetTempPath(), "LanTrans-UI-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(directory);
        try {
            var paths = new List<string>();
            foreach (string name in new[] { "项目说明.txt", "设计规范-第一版.txt", "局域网传输方案-含中文以及比较长的文件名称-用于检查自动换行而不是省略显示.txt", "配置文件.json" }) {
                string path = Path.Combine(directory, name); File.WriteAllText(path, "UI fixture"); paths.Add(path);
            }
            foreach (string name in new[] { "设计源文件", "项目完整目录" }) { string path = Path.Combine(directory, name); Directory.CreateDirectory(path); paths.Add(path); }
            var add = typeof(LanTrans.Shell).GetMethod("AddAttachments", BindingFlags.Instance | BindingFlags.NonPublic);
            add.Invoke(shell, new object[] { paths });
            add.Invoke(shell, new object[] { paths });
            var items = (StackPanel)window.FindName("AttachmentItems");
            var panel = (Border)window.FindName("AttachmentPanel");
            var pending = (List<string>)typeof(LanTrans.Shell).GetField("attachments", BindingFlags.Instance | BindingFlags.NonPublic).GetValue(shell);
            if (items.Children.Count != 6 || pending.Count != 6 || panel.Visibility != Visibility.Visible)
                throw new InvalidOperationException("Every unique attachment must have a visible list entry.");
            for (int index = 0; index < paths.Count; index++) {
                var row = (Grid)items.Children[index];
                var details = (StackPanel)row.Children[1];
                var name = (TextBlock)details.Children[0];
                if (name.Text != Path.GetFileName(paths[index]) || name.TextWrapping != TextWrapping.Wrap || name.TextTrimming != TextTrimming.None)
                    throw new InvalidOperationException("Attachment names must be complete and wrapped.");
                if (!Object.ReferenceEquals(((Image)row.Children[0]).Source, index >= 4 ? LanTrans.RuntimeAssets.FolderIcon() : LanTrans.RuntimeAssets.FileIcon()))
                    throw new InvalidOperationException("Attachment types must distinguish folders and files.");
            }
            ((TextBox)window.FindName("MessageInput")).Text = "请查收这些文件和文件夹。";
            await window.Dispatcher.InvokeAsync(new Action(() => window.UpdateLayout()), DispatcherPriority.ApplicationIdle);
            Render(window, Path.Combine(Path.GetDirectoryName(screenshot), "ui-attachments.png"));
            window.Width = window.MinWidth; window.Height = window.MinHeight;
            await window.Dispatcher.InvokeAsync(new Action(() => window.UpdateLayout()), DispatcherPriority.ApplicationIdle);
            var scroll = (ScrollViewer)window.FindName("AttachmentScroll");
            if (scroll.ExtentWidth > scroll.ViewportWidth + 1)
                throw new InvalidOperationException("Attachment list must not clip names horizontally.");
            var send = (Button)window.FindName("SendButton");
            var input = (TextBox)window.FindName("MessageInput");
            if (input.ActualHeight < 70 || send.TranslatePoint(new Point(0, send.ActualHeight), root).Y > root.ActualHeight)
                throw new InvalidOperationException("Composer must remain usable at minimum window size.");
            scroll.ScrollToEnd();
            await window.Dispatcher.InvokeAsync(new Action(() => window.UpdateLayout()), DispatcherPriority.ApplicationIdle);
            Render(window, Path.Combine(Path.GetDirectoryName(screenshot), "ui-attachments-small.png"));
            var many = new List<string>();
            for (int index = 0; index < 12; index++) {
                string path = Path.Combine(directory, "更多附件-" + index + ".txt"); File.WriteAllText(path, "UI fixture"); many.Add(path);
            }
            add.Invoke(shell, new object[] { many });
            await window.Dispatcher.InvokeAsync(new Action(() => window.UpdateLayout()), DispatcherPriority.ApplicationIdle);
            if (items.Children.Count != 18 || scroll.ScrollableHeight <= 0)
                throw new InvalidOperationException("Large attachment selections must remain accessible by scrolling.");
            ((Button)window.FindName("ClearAttachmentsButton")).RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
            add.Invoke(shell, new object[] { paths });
            var lastRow = (Grid)items.Children[5];
            ((Button)lastRow.Children[2]).RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
            if (pending.Count != 5 || pending.Contains(paths[5]) || items.Children.Count != 5)
                throw new InvalidOperationException("Remove must update both list and pending send paths.");
            ((Button)window.FindName("ClearAttachmentsButton")).RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
            if (pending.Count != 0 || items.Children.Count != 0 || panel.Visibility != Visibility.Collapsed || input.Text != "请查收这些文件和文件夹。")
                throw new InvalidOperationException("Clear must hide empty list without changing message text.");
            add.Invoke(shell, new object[] { paths });
            ((ListBox)window.FindName("ContactList")).SelectedItem = null;
            var other = new LanTrans.Contact { Id = testId + "-other", Name = "另一个测试设备" };
            contacts.Add(other.Id, other);
            typeof(LanTrans.Shell).GetMethod("UpdateContacts", BindingFlags.Instance | BindingFlags.NonPublic).Invoke(shell, new object[] { true });
            ((ListBox)window.FindName("ContactList")).SelectedItem = other;
            if (pending.Count != 0 || panel.Visibility != Visibility.Collapsed)
                throw new InvalidOperationException("Changing recipients must clear pending attachments.");
            contacts.Remove(other.Id);
        } finally {
            contacts.Remove(testId);
            Directory.Delete(directory, true);
        }
        window.Width = defaultWidth; window.Height = defaultHeight;
        await window.Dispatcher.InvokeAsync(new Action(() => window.UpdateLayout()), DispatcherPriority.ApplicationIdle);
    }
    private static void Render(Window window, string path) {
            window.UpdateLayout();
            var bitmap = new RenderTargetBitmap((int)window.ActualWidth, (int)window.ActualHeight, 96, 96, PixelFormats.Pbgra32);
            bitmap.Render(window);
            var encoder = new PngBitmapEncoder(); encoder.Frames.Add(BitmapFrame.Create(bitmap));
            using (var file = File.Create(path)) encoder.Save(file);
    }
    private static async Task VerifyBubbleLayout(LanTrans.Shell shell, Window owner, string screenshot) {
        var panel = new StackPanel();
        var fixture = new Window { Title = "Bubble layout regression", Width = 640, Height = 1000, Content = new Border { Padding = new Thickness(14), Background = Brushes.White, Child = panel }, Owner = owner, Resources = owner.Resources, FontFamily = owner.FontFamily, FontSize = 14, Background = Brushes.White };
        var render = typeof(LanTrans.Shell).GetMethod("Message", BindingFlags.Instance | BindingFlags.NonPublic);
        Func<string, string, string, string, StackPanel> add = (body, files, direction, transfer) => {
            var node = new XElement("message", new XAttribute("name", "这是一个很长但不应该撑大气泡宽度的发送者名称"), new XAttribute("direction", direction), new XAttribute("transfer", transfer), new XAttribute("directory", "C:\\Downloads"), new XElement("body", body), new XElement("files", files));
            var message = (StackPanel)render.Invoke(shell, new object[] { node, DateTime.Now }); panel.Children.Add(message); return message;
        };
        var shortIncoming = add("好", "", "in", "");
        var shortOutgoing = add("收到", "", "out", "");
        var multiline = add("第一行\n第二行内容稍长一些", "", "in", "");
        var longText = add(String.Concat(Enumerable.Repeat("较长消息自动换行且不会超出会话区域。", 4)), "", "out", "");
        var offered = add("", "报告.pdf", "in", "offered");
        var completed = add("", "报告.pdf", "in", "complete");
        var longFile = add("附件说明", "这是一个非常长的中文文件名称需要在有限宽度内完整自动换行而不是隐藏.pdf\n第二个文件.txt", "in", "offered");
        fixture.Show();
        try {
            await fixture.Dispatcher.InvokeAsync(new Action(() => fixture.UpdateLayout()), DispatcherPriority.ApplicationIdle);
            if (((SolidColorBrush)((Border)shortOutgoing.Children.OfType<Border>().Single()).Background).Color != (Color)ColorConverter.ConvertFromString("#E7F3FA")) throw new InvalidOperationException("Outgoing bubbles must use the light blue color.");
            foreach (var message in new[] { shortIncoming, shortOutgoing }) if (((Border)message.Children.OfType<Border>().Single()).ActualWidth > 120) throw new InvalidOperationException("Short text bubbles must not stretch to sender names, status labels or conversation width.");
            if (((Border)shortOutgoing.Children.OfType<Border>().Single()).ActualHeight > ((Border)shortIncoming.Children.OfType<Border>().Single()).ActualHeight + 2) throw new InvalidOperationException("Short single-line text must not wrap just because a bubble shrinks to its natural width.");
            if (((Border)multiline.Children.OfType<Border>().Single()).ActualWidth <= ((Border)shortIncoming.Children.OfType<Border>().Single()).ActualWidth) throw new InvalidOperationException("Bubble width must follow actual rendered text, including multiple lines.");
            foreach (var message in new[] { longText, longFile }) if (((Border)message.Children.OfType<Border>().Single()).ActualWidth > 480) throw new InvalidOperationException("Long message bubbles must stay within the available width.");
            foreach (var message in new[] { offered, completed, longFile }) {
                var bubble = (Border)message.Children.OfType<Border>().Single(); var content = (StackPanel)bubble.Child;
                var row = content.Children.OfType<LanTrans.CompactAttachmentRow>().Single();
                var button = row.Children.OfType<Button>().Single();
                var filename = row.Children.OfType<StackPanel>().Single(); if(filename.Children.OfType<DockPanel>().Any(n=>n.Children.OfType<Image>().Count()!=1))throw new InvalidOperationException("Attachment icon missing");
                if (Grid.GetColumn(button) != 1 || content.Children.OfType<Button>().Any()) throw new InvalidOperationException("Attachment action must share the filename row instead of adding a separate action row.");
                if (button.TranslatePoint(new Point(button.ActualWidth, 0), row).X > row.ActualWidth + 1 || filename.ActualWidth < 25) throw new InvalidOperationException("Filename and action must remain usable without overflowing.");
            }
            Render(fixture, Path.Combine(Path.GetDirectoryName(screenshot), "ui-bubbles.png"));
            fixture.Width = 440;
            await fixture.Dispatcher.InvokeAsync(new Action(() => fixture.UpdateLayout()), DispatcherPriority.ApplicationIdle);
            foreach (var message in new[] { longText, longFile }) if (((Border)message.Children.OfType<Border>().Single()).ActualWidth > ((FrameworkElement)fixture.Content).ActualWidth) throw new InvalidOperationException("Bubbles must reflow when available width shrinks.");
        } finally { fixture.Close(); }
    }
    private static async Task VerifyImages(LanTrans.Shell shell, Window window, LanTrans.NativeEngine engine, string screenshot) {
        var flags = BindingFlags.Instance | BindingFlags.NonPublic;
        var shellType = typeof(LanTrans.Shell);
        var poll = shellType.GetMethod("Poll", flags);
        var imageStore = (LanTrans.ImageStore)shellType.GetField("images", flags).GetValue(shell);
        var histories = (Dictionary<string, XElement>)shellType.GetField("history", flags).GetValue(shell);
        string fixture = Path.Combine(Path.GetTempPath(), "LanTrans-image-" + Guid.NewGuid().ToString("N") + ".png");
        var visual = new DrawingVisual();
        using (var canvas = visual.RenderOpen()) {
            canvas.DrawRectangle(new SolidColorBrush(Color.FromRgb(19, 117, 104)), null, new Rect(0, 0, 480, 280));
            canvas.DrawEllipse(new SolidColorBrush(Color.FromRgb(220, 245, 229)), null, new Point(140, 140), 72, 72);
            canvas.DrawRoundedRectangle(Brushes.White, null, new Rect(255, 75, 155, 130), 18, 18);
        }
        var bitmap = new RenderTargetBitmap(480, 280, 96, 96, PixelFormats.Pbgra32); bitmap.Render(visual);
        var encoder = new PngBitmapEncoder(); encoder.Frames.Add(BitmapFrame.Create(bitmap));
        using (var output = File.Create(fixture)) encoder.Save(output);
        byte[] payload = File.ReadAllBytes(fixture);
        var server = new System.Net.Sockets.TcpListener(System.Net.IPAddress.Loopback, 0);
        server.Start();
        int peerPort = ((System.Net.IPEndPoint)server.LocalEndpoint).Port;
        using (var udp = new System.Net.Sockets.UdpClient(new System.Net.IPEndPoint(System.Net.IPAddress.Loopback, peerPort))) {
            try {
                string token = "LT3-" + new string('e', 64), peerId = "device-" + new string('e', 64);
                int port = (int)shellType.GetField("port", flags).GetValue(shell);
                int sequence = Environment.TickCount & 0x3fffffff;
                Action<long, string, string> packet = (command, body, extra) => {
                    byte[] bytes = System.Text.Encoding.UTF8.GetBytes("1:" + (++sequence) + ":" + token + ":IMAGE-TEST:" + command + ":" + body + "\0" + extra);
                    udp.Send(bytes, bytes.Length, new System.Net.IPEndPoint(System.Net.IPAddress.Loopback, port));
                };
                packet(0x01 | 0x00200000 | 0x00800000 | 0x01000000, "图片测试设备", "QA\0");
                for (int attempt = 0; attempt < 30; attempt++) {
                    await (Task)poll.Invoke(shell, null);
                    if ((await engine.Snapshot()).Element("hosts").Elements("host").Any(node => (string)node.Attribute("id") == peerId)) break;
                    await Task.Delay(60);
                }
                var receiveTask = Task.Run(async delegate {
                    using (var client = await server.AcceptTcpClientAsync()) {
                        using (var stream = client.GetStream()) {
                            byte[] request = new byte[8192];
                            int length = await stream.ReadAsync(request, 0, request.Length);
                            if (length == 0) throw new InvalidOperationException("Image TCP request missing.");
                            await stream.WriteAsync(payload, 0, payload.Length);
                        }
                    }
                });
                packet(0x20 | 0x100 | 0x00800000 | 0x00200000, "", "0:测试图片.png:" + payload.Length.ToString("x") + ":" + DateTimeOffset.UtcNow.ToUnixTimeSeconds().ToString("x") + ":1000001:\a");
                string id = "r-" + peerId + "-" + sequence;
                XElement imageMessage = null;
                for (int attempt = 0; attempt < 100; attempt++) {
                    await (Task)poll.Invoke(shell, null);
                    if (histories.TryGetValue(id, out imageMessage) && (string)imageMessage.Attribute("imageState") == "ready") break;
                    await Task.Delay(60);
                }
                if (imageMessage == null || (string)imageMessage.Attribute("imageState") != "ready") throw new InvalidOperationException("Image must auto-cache without asking for a destination: " + imageMessage);
                await receiveTask;
                string path = (string)imageMessage.Attribute("imagePath");
                if (!imageStore.Owns(path) || !File.ReadAllBytes(path).SequenceEqual(payload)) throw new InvalidOperationException("Image cache must preserve exact original bytes.");
                var list = (ListBox)window.FindName("ContactList");
                list.SelectedItem = list.Items.Cast<LanTrans.Contact>().First(contact => contact.Id == peerId);
                await window.Dispatcher.InvokeAsync(new Action(() => window.UpdateLayout()), DispatcherPriority.ApplicationIdle);
                Render(window, Path.Combine(Path.GetDirectoryName(screenshot), "ui-images.png"));
                if (!((StackPanel)window.FindName("MessagePanel")).Children.Cast<FrameworkElement>().SelectMany(DescendantText).Any(text => text.Contains("单击查看"))) throw new InvalidOperationException("Image thumbnail must be visible inside the actual conversation.");
                var panel = (StackPanel)shellType.GetMethod("ImageMessage", flags).Invoke(shell, new object[] { imageMessage });
                var thumbnail = ((Grid)panel.Children[0]).Children.OfType<Button>().FirstOrDefault();
                if (thumbnail == null || !(thumbnail.Content is Image)) throw new InvalidOperationException("Received image must be a clickable thumbnail, not an attachment label.");
                panel.Measure(new Size(320, 300)); panel.Arrange(new Rect(0, 0, 320, 300)); panel.UpdateLayout();
                var clip=((Image)thumbnail.Content).Clip as RectangleGeometry;
                if(clip==null || clip.RadiusX!=8 || clip.RadiusY!=8 || clip.Rect.Width<=0 || clip.Rect.Height<=0) throw new InvalidOperationException("Image thumbnail must have rounded corners at its displayed size.");
                thumbnail.RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
                Window viewer = null;
                for (int attempt = 0; attempt < 50 && viewer == null; attempt++) { await Task.Delay(30); viewer = Application.Current.Windows.Cast<Window>().FirstOrDefault(value => value.Title == "图片预览 · LanTrans"); }
                if (viewer == null || viewer.Icon == null || viewer.FindName("SaveImageButton") == null || ((Image)viewer.FindName("PreviewImage")).Source == null) throw new InvalidOperationException("Independent image viewer must contain image, own icon and Save button.");
                var printButton = viewer.FindName("PrintImageButton") as Button;
                if (printButton == null || !(printButton.Content is Image) || !Object.ReferenceEquals(((Image)printButton.Content).Source, LanTrans.RuntimeAssets.PrintIcon())) throw new InvalidOperationException("Image preview needs the supplied print icon.");
                var previewPrintService=(LanTrans.RemotePrintService)shellType.GetField("remotePrint",flags).GetValue(shell);
                bool previewConfigured=previewPrintService!=null && new[]{"standard","high"}.Any(tier=>File.Exists(previewPrintService.BindingPath(tier)));
                if (printButton.IsEnabled!=previewConfigured) throw new InvalidOperationException("Local preview printing must depend on an explicitly bound current preset.");
                Render(viewer, Path.Combine(Path.GetDirectoryName(screenshot), "ui-image-viewer.png"));
                var viewport = (LanTrans.ZoomImage)viewer.FindName("ImageViewport");
                viewport.PanBy(new Vector(80, 60));
                if (viewport.Zoom != 1 || viewport.Offset.Length != 0) throw new InvalidOperationException("Fit-to-window images must not pan.");
                viewport.RaiseEvent(new System.Windows.Input.MouseWheelEventArgs(System.Windows.Input.Mouse.PrimaryDevice, Environment.TickCount, 120) { RoutedEvent = System.Windows.Input.Mouse.MouseWheelEvent });
                if (viewport.Zoom <= 1) throw new InvalidOperationException("Mouse wheel must zoom the image.");
                viewport.ZoomAt(600, new Point(viewport.ActualWidth / 2, viewport.ActualHeight / 2));
                viewport.PanBy(new Vector(40, 30));
                if (viewport.Offset.Length == 0 || viewport.Picture.Cursor != System.Windows.Input.Cursors.SizeAll || !viewport.ClipToBounds) throw new InvalidOperationException("Zoomed images must pan within a clipped viewport.");
                viewport.PanBy(new Vector(100000, 100000));
                if (viewport.Offset.X >= 100000 || viewport.Offset.Y >= 100000) throw new InvalidOperationException("Pan must be bounded so the image cannot be lost.");
                Render(viewer, Path.Combine(Path.GetDirectoryName(screenshot), "ui-image-zoom.png"));
                viewport.ZoomAt(-12000, new Point(0, 0));
                viewport.PanBy(new Vector(50, 50));
                if (viewport.Zoom != 1 || viewport.Offset.Length != 0) throw new InvalidOperationException("Zooming back to fit must recenter and disable dragging.");
                var prefs = (LanTrans.Preferences)shellType.GetField("preferences", flags).GetValue(shell);
                bool oldCloseToTray = prefs.CloseToTray;
                try {
                    foreach (bool closeToTray in new[] { true, false }) {
                        prefs.CloseToTray = closeToTray;
                        for (int closeMode = 0; closeMode < 3; closeMode++) {
                            if (!viewer.IsVisible) { viewer = (Window)shellType.GetMethod("CreateImageWindow", flags).Invoke(shell, new object[] { path, LanTrans.ImageStore.Load(path, 360), imageMessage }); viewer.Show(); }
                            if (closeMode == 0) {
                                var closeArgs = new RoutedEventArgs(Button.ClickEvent);
                                ((Button)viewer.FindName("CloseImageButton")).RaiseEvent(closeArgs);
                                if (!closeArgs.Handled) throw new InvalidOperationException("Viewer close must consume its own click event.");
                            } else if (closeMode == 1) {
                                viewer.RaiseEvent(new System.Windows.Input.KeyEventArgs(System.Windows.Input.Keyboard.PrimaryDevice, PresentationSource.FromVisual(viewer), Environment.TickCount, System.Windows.Input.Key.Escape) { RoutedEvent = System.Windows.Input.Keyboard.PreviewKeyDownEvent });
                            } else viewer.Close();
                            await window.Dispatcher.InvokeAsync(new Action(() => { }), DispatcherPriority.ApplicationIdle);
                            if (viewer.IsVisible || !window.IsVisible || Application.Current.MainWindow != window || window.Dispatcher.HasShutdownStarted || !engine.IsRunning) throw new InvalidOperationException("Closing an image preview must leave the main window and engine running in both close modes.");
                            if ((string)(await engine.Snapshot()).Attribute("api") != "4") throw new InvalidOperationException("Communication must remain usable after closing image preview.");
                        }
                    }
                } finally { prefs.CloseToTray = oldCloseToTray; }
                string copy = fixture + ".copy.png";
                try {
                    LanTrans.ImageStore.SaveCopy(path, copy, false);
                    if (!File.ReadAllBytes(copy).SequenceEqual(payload)) throw new InvalidOperationException("Save image must retain its original format and bytes.");
                    bool refused = false;
                    try { LanTrans.ImageStore.SaveCopy(path, copy, false); } catch (IOException) { refused = true; }
                    if (!refused) throw new InvalidOperationException("Existing save destination must not be silently overwritten.");
                } finally { if (File.Exists(copy)) File.Delete(copy); }
                if (imageStore.Owns(fixture)) throw new InvalidOperationException("External files must not be treated as trusted cache paths.");
                string invalid = fixture + ".invalid.png";
                File.WriteAllText(invalid, "not an image");
                try {
                    bool rejected = false;
                    try { LanTrans.ImageStore.Load(invalid, 360); } catch { rejected = true; }
                    if (!rejected) throw new InvalidOperationException("Disguised images must not be rendered.");
                } finally { File.Delete(invalid); }
                shellType.GetMethod("SaveHistory", flags).Invoke(shell, null);
                string storage = (string)shellType.GetField("storage", flags).GetValue(shell);
                if (!XElement.Load(storage).Element("messages").Elements("message").Any(node => (string)node.Attribute("id") == id && (string)node.Attribute("imagePath") == path)) throw new InvalidOperationException("Cached image references must survive history persistence.");
                packet(0x20 | 0x100 | 0x00800000 | 0x00200000, "普通附件不能自动接收", "0:普通图片.png:" + payload.Length.ToString("x") + ":0:1:\a");
                string ordinaryId = "r-" + peerId + "-" + sequence;
                for (int attempt = 0; attempt < 30 && !histories.ContainsKey(ordinaryId); attempt++) { await Task.Delay(40); await (Task)poll.Invoke(shell, null); }
                if (!histories.ContainsKey(ordinaryId) || (string)histories[ordinaryId].Attribute("kind") == "image" || (string)histories[ordinaryId].Attribute("transfer") != "offered" || server.Pending()) throw new InvalidOperationException("Unmarked file attachments must remain manual even when their extension is PNG.");
                packet(0x20 | 0x100 | 0x00800000 | 0x00200000, "超限图片不能自动接收", "0:大图片.png:3200001:0:1000001:\a");
                string largeId = "r-" + peerId + "-" + sequence;
                for (int attempt = 0; attempt < 30 && !histories.ContainsKey(largeId); attempt++) { await Task.Delay(40); await (Task)poll.Invoke(shell, null); }
                if (!histories.ContainsKey(largeId) || (string)histories[largeId].Attribute("kind") == "image" || server.Pending()) throw new InvalidOperationException("Oversized advertised images must not auto-download.");
                string largeBmp = fixture + ".large.bmp", largeCache = fixture + ".large-cache", fileOnly = fixture + ".file-only.png";
                try {
                    var bmp = new BmpBitmapEncoder();
                    bmp.Frames.Add(BitmapFrame.Create(BitmapSource.Create(3200, 2400, 96, 96, PixelFormats.Bgr24, null, new byte[3200 * 2400 * 3], 3200 * 3)));
                    using (var output = File.Create(largeBmp)) bmp.Save(output);
                    if (new FileInfo(largeBmp).Length <= 20L * 1024 * 1024) throw new InvalidOperationException("Large-image fixture must exceed the old limit.");
                    var largeStore = new LanTrans.ImageStore(largeCache);
                    string imported = largeStore.Import(largeBmp);
                    if (!File.Exists(imported) || LanTrans.ImageStore.Load(imported, 360).PixelWidth == 0) throw new InvalidOperationException("Valid images above 20 MB must import and preview.");
                    largeStore.CheckBudget(50L * 1024 * 1024);
                    bool oversized = false; try { largeStore.CheckBudget(50L * 1024 * 1024 + 1); } catch (IOException) { oversized = true; }
                    if (!oversized) throw new InvalidOperationException("Images larger than 50 MB must be refused.");
                    using (var output = File.Create(fileOnly)) output.SetLength(64L * 1024 * 1024);
                    shellType.GetMethod("AddFileAttachments", flags).Invoke(shell, new object[] { new[] { fileOnly } });
                    ((TextBox)window.FindName("MessageInput")).Text = "大文件按普通文件发送";
                    await (Task)shellType.GetMethod("Send", flags).Invoke(shell, null);
                    if (!histories.Values.Any(node => (string)node.Attribute("direction") == "out" && (string)node.Element("body") == "大文件按普通文件发送" && (string)node.Attribute("kind") != "image" && ((string)node.Element("files") ?? "").Contains(Path.GetFileName(fileOnly)))) throw new InvalidOperationException("File picker attachments above 50 MB must remain unrestricted ordinary files, including image extensions.");
                } finally { File.Delete(largeBmp); File.Delete(fileOnly); if (Directory.Exists(largeCache)) Directory.Delete(largeCache, true); }
                string mixedFile = fixture + ".txt", mixedFolder = fixture + ".folder";
                File.WriteAllText(mixedFile, "ordinary attachment"); Directory.CreateDirectory(mixedFolder);
                try {
                    shellType.GetMethod("AddAttachments", flags).Invoke(shell, new object[] { new[] { fixture, mixedFile, mixedFolder } });
                    var input = (TextBox)window.FindName("MessageInput");
                    var enter = shellType.GetMethod("HandleComposerEnter", flags);
                    input.Text = "前选中后"; input.Select(1, 2);
                    int beforeEnter = histories.Count;
                    await (Task)enter.Invoke(shell, new object[] { System.Windows.Input.ModifierKeys.Shift, false });
                    if (input.Text != "前" + Environment.NewLine + "后" || input.SelectionStart != 1 + Environment.NewLine.Length || histories.Count != beforeEnter) throw new InvalidOperationException("Shift+Enter must replace selection with a newline, keep the caret after it, and not send attachments.");
                    shellType.GetField("composingText", flags).SetValue(shell, true);
                    try {
                        bool handled = await (Task<bool>)enter.Invoke(shell, new object[] { System.Windows.Input.ModifierKeys.None, false });
                        if (handled || histories.Count != beforeEnter) throw new InvalidOperationException("IME candidate confirmation must not submit a message.");
                    } finally { shellType.GetField("composingText", flags).SetValue(shell, false); }
                    await (Task)enter.Invoke(shell, new object[] { System.Windows.Input.ModifierKeys.None, true });
                    await (Task)enter.Invoke(shell, new object[] { System.Windows.Input.ModifierKeys.Control, false });
                    if (histories.Count != beforeEnter) throw new InvalidOperationException("Held Enter and the obsolete Ctrl+Enter shortcut must not send.");
                    ((TextBox)window.FindName("MessageInput")).Text = "图文与文件混合发送 \r\n \t\n　";
                    var key = new System.Windows.Input.KeyEventArgs(System.Windows.Input.Keyboard.PrimaryDevice, PresentationSource.FromVisual(window), Environment.TickCount, System.Windows.Input.Key.Enter) { RoutedEvent = System.Windows.Input.Keyboard.PreviewKeyDownEvent };
                    input.RaiseEvent(key);
                    if (!key.Handled) throw new InvalidOperationException("Enter must submit rather than insert a newline.");
                    for (int attempt = 0; attempt < 100 && (bool)shellType.GetField("sending", flags).GetValue(shell); attempt++) await Task.Delay(30);
                    var ordinary = histories.Values.FirstOrDefault(node => (string)node.Element("body") == "图文与文件混合发送" && (string)node.Attribute("direction") == "out");
                    var sentImage = histories.Values.FirstOrDefault(node => (string)node.Attribute("kind") == "image" && (string)node.Attribute("direction") == "out" && (string)node.Attribute("peer") == peerId);
                    if (ordinary == null || ((string)ordinary.Element("files")).Split('\n').Length != 2 || sentImage == null || (string)sentImage.Attribute("imageState") != "ready") throw new InvalidOperationException("Mixed sends must create ordinary text/file attachments plus an independent cached image message.");
                    string sentPath = (string)sentImage.Attribute("imagePath");
                    File.Delete(fixture);
                    if (!imageStore.Owns(sentPath) || !File.ReadAllBytes(sentPath).SequenceEqual(payload)) throw new InvalidOperationException("Sending must snapshot the image so moving the original does not break it.");
                    var pending = (List<string>)shellType.GetField("attachments", flags).GetValue(shell);
                    if (pending.Count != 0 || ((TextBox)window.FindName("MessageInput")).Text.Length != 0) throw new InvalidOperationException("Successful mixed sends must clear only successfully submitted content.");
                    var renderMessage = shellType.GetMethod("Message", flags);
                    foreach (string body in new[] { "", " \r\n\t", "说明文字 \r\n " }) {
                        var node = new XElement("message", new XAttribute("direction", "out"), new XElement("body", body), new XElement("files", mixedFile));
                        var wrapper = (StackPanel)renderMessage.Invoke(shell, new object[] { node, DateTime.Now });
                        var content = (StackPanel)((Border)wrapper.Children.OfType<Border>().Single()).Child;
                        bool hasText = body.TrimEnd().Length > 0;
                        if (content.Children.OfType<RichTextBox>().Any() != hasText || content.Children.OfType<Border>().Any(border => border.Height == 1) != hasText) throw new InvalidOperationException("File-only bubbles must have neither a blank text block nor a divider; text+file bubbles need one divider.");
                    }
                    string plain = "纯文字保留尾部 \r\n ";
                    ((TextBox)window.FindName("MessageInput")).Text = plain;
                    await (Task)shellType.GetMethod("Send", flags).Invoke(shell, null);
                    if (!histories.Values.Any(node => (string)node.Attribute("direction") == "out" && (string)node.Element("body") == plain.Replace("\r\n", "\n"))) throw new InvalidOperationException("Text-only sends must retain intentional trailing whitespace.");
                    shellType.GetMethod("AddAttachments", flags).Invoke(shell, new object[] { new[] { mixedFile } });
                    ((TextBox)window.FindName("MessageInput")).Text = " \r\n\t";
                    await (Task)enter.Invoke(shell, new object[] { System.Windows.Input.ModifierKeys.None, false });
                    if (!histories.Values.Any(node => (string)node.Attribute("direction") == "out" && String.IsNullOrEmpty((string)node.Element("body")) && ((string)node.Element("files") ?? "").Contains(Path.GetFileName(mixedFile)))) throw new InvalidOperationException("Whitespace plus file must be transmitted as a file-only message.");
                } finally { File.Delete(mixedFile); Directory.Delete(mixedFolder); }
                shellType.GetMethod("SaveHistory", flags).Invoke(shell, null);
                histories.Clear();
                shellType.GetMethod("LoadHistory", flags).Invoke(shell, null);
                if (!histories.ContainsKey(id) || (string)histories[id].Attribute("imageState") != "ready" || !File.Exists((string)histories[id].Attribute("imagePath"))) throw new InvalidOperationException("Reloading local history must restore a completed image, not download it again.");
            } finally { server.Stop(); File.Delete(fixture); }
        }
    }
}
