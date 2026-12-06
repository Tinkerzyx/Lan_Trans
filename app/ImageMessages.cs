using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using System.Xml.Linq;

namespace LanTrans {
    internal sealed class ZoomImage : Grid {
        internal readonly Image Picture;
        internal double Zoom { get; private set; }
        internal Vector Offset { get; private set; }
        private Point dragPoint;
        private bool dragging;
        internal ZoomImage(BitmapSource source) {
            Zoom = 1;
            ClipToBounds = true;
            Background = Brushes.Transparent;
            Picture = new Image { Source = source, Stretch = Stretch.Uniform, RenderTransformOrigin = new Point(0.5, 0.5) };
            Children.Add(Picture);
            SizeChanged += delegate { ApplyTransform(); };
            MouseWheel += (sender, args) => { ZoomAt(args.Delta, args.GetPosition(this)); args.Handled = true; };
            Picture.MouseLeftButtonDown += (sender, args) => {
                if (Zoom <= 1) return;
                dragPoint = args.GetPosition(this); dragging = Picture.CaptureMouse(); args.Handled = true;
            };
            Picture.MouseMove += (sender, args) => {
                if (!dragging || args.LeftButton != MouseButtonState.Pressed) return;
                Point position = args.GetPosition(this); PanBy(position - dragPoint); dragPoint = position;
            };
            Picture.MouseLeftButtonUp += (sender, args) => { dragging = false; Picture.ReleaseMouseCapture(); };
            Picture.LostMouseCapture += delegate { dragging = false; };
        }
        internal void ZoomAt(int delta, Point position) {
            double previous = Zoom;
            Zoom = Math.Max(1, Math.Min(8, Zoom * Math.Pow(1.2, delta / 120.0)));
            Vector anchor = position - new Point(ActualWidth / 2, ActualHeight / 2);
            Offset = anchor - (anchor - Offset) * (Zoom / previous);
            if (Zoom == 1) { Offset = new Vector(); dragging = false; Picture.ReleaseMouseCapture(); }
            ApplyTransform();
        }
        internal void PanBy(Vector distance) { if (Zoom > 1) { Offset += distance; ApplyTransform(); } }
        private void ApplyTransform() {
            var source = (BitmapSource)Picture.Source;
            double fit = Math.Min(ActualWidth / source.Width, ActualHeight / source.Height);
            double horizontal = Math.Max(0, (source.Width * fit * Zoom - ActualWidth) / 2);
            double vertical = Math.Max(0, (source.Height * fit * Zoom - ActualHeight) / 2);
            Offset = new Vector(Math.Max(-horizontal, Math.Min(horizontal, Offset.X)), Math.Max(-vertical, Math.Min(vertical, Offset.Y)));
            var transforms = new TransformGroup();
            transforms.Children.Add(new ScaleTransform(Zoom, Zoom));
            transforms.Children.Add(new TranslateTransform(Offset.X, Offset.Y));
            Picture.RenderTransform = transforms;
            Picture.Cursor = Zoom > 1 ? Cursors.SizeAll : Cursors.Arrow;
        }
    }
    internal sealed partial class Shell {
        private readonly ImageStore images;
        private readonly Dictionary<string, string> pendingImages = new Dictionary<string, string>();
        private readonly Dictionary<string, BitmapSource> thumbnails = new Dictionary<string, BitmapSource>();
        private bool processingImages, sending;
        private void ImageChanged(XElement node, string state, string error = "") {
            node.SetAttributeValue("imageState", state);
            node.SetAttributeValue("imageError", error);
            historyDirty = true; messageSignature = null;
        }
        private async Task BeginImageReceive(XElement node) {
            try {
                long size;
                if (!Int64.TryParse(Attribute(node, "imageSize"), out size)) throw new IOException("图片大小无效。");
                images.CheckBudget(size);
                string name = (string)node.Element("files") ?? "";
                if (name != Path.GetFileName(name) || name.IndexOfAny(Path.GetInvalidFileNameChars()) >= 0 || !ImageStore.Supports(name)) throw new IOException("图片名称无效。");
                string directory = images.NewDirectory(Attribute(node, "id"));
                node.SetAttributeValue("imagePath", Path.Combine(directory, name));
                node.SetAttributeValue("imageStarted", DateTime.UtcNow.ToString("o"));
                ImageChanged(node, "receiving");
                await core.ReceiveFiles(Attribute(node, "id"), directory);
            } catch (Exception error) { ImageChanged(node, "error", error.Message); }
        }
        private async Task ProcessImages() {
            if (processingImages) return;
            processingImages = true;
            try {
                var incoming = history.Values.Where(node => Attribute(node, "kind") == "image" && Attribute(node, "direction") == "in").ToList();
                foreach (var node in incoming.Where(node => Attribute(node, "imageState") == "receiving")) {
                    string transfer = Attribute(node, "transfer");
                    if (transfer == "complete") {
                        try {
                            string path = Attribute(node, "imagePath");
                            if (!images.Owns(path) || new FileInfo(path).Length != Int64.Parse(Attribute(node, "imageSize"))) throw new IOException("图片缓存不完整。");
                            await Task.Run(() => ImageStore.Load(path, 360));
                            ImageChanged(node, "ready");
                        } catch (Exception error) { ImageChanged(node, "error", "图片无法显示：" + error.Message); }
                    } else {
                        DateTime started;
                        if (transfer == "error" || transfer == "unavailable") ImageChanged(node, "error", "图片传输失败，请让发送方保持在线后重试。");
                        else if (DateTime.TryParse(Attribute(node, "imageStarted"), out started) && DateTime.UtcNow - started.ToUniversalTime() > TimeSpan.FromMinutes(2)) {
                            try { await core.CancelTransfer(Attribute(node, "id")); } catch { }
                            ImageChanged(node, "error", "图片接收超时，可重新接收。");
                        }
                    }
                }
                if (!incoming.Any(node => Attribute(node, "imageState") == "receiving")) {
                    var next = incoming.FirstOrDefault(node => String.IsNullOrEmpty(Attribute(node, "imageState")) && Attribute(node, "transfer") == "offered");
                    if (next != null) await BeginImageReceive(next);
                }
                UpdateConversation();
                if (historyDirty) SaveHistory();
            } finally { processingImages = false; }
        }
        private FrameworkElement ImageMessage(XElement node) {
            var panel = new StackPanel();
            string path = Attribute(node, "imagePath");
            if (Attribute(node, "imageState") == "ready" && images.Owns(path) && File.Exists(path)) {
                try {
                    BitmapSource source;
                    if (!thumbnails.TryGetValue(path, out source)) {
                        source = ImageStore.Load(path, 360);
                        if (thumbnails.Count >= 64) thumbnails.Clear();
                        thumbnails[path] = source;
                    }
                    var thumbnail = new Image { Source = source, MaxWidth = 280, MaxHeight = 200, Stretch = Stretch.Uniform, HorizontalAlignment = HorizontalAlignment.Left, Cursor = Cursors.Hand, ToolTip = "单击查看图片" };
                    thumbnail.SizeChanged += delegate { thumbnail.Clip = new RectangleGeometry(new Rect(0, 0, thumbnail.ActualWidth, thumbnail.ActualHeight), 8, 8); };
                    var open = new Button { Content = thumbnail, Padding = new Thickness(0), BorderThickness = new Thickness(0), Background = Brushes.Transparent, HorizontalAlignment = HorizontalAlignment.Left, ToolTip = "查看图片" };
                    open.Click += delegate { OpenImage(node); };
                    var picture = new Grid { HorizontalAlignment=HorizontalAlignment.Left }; picture.Children.Add(open);
                    var printOverlay = RemotePrintButton(node);
                    if (printOverlay != null) {
                        printOverlay.HorizontalAlignment=HorizontalAlignment.Right; printOverlay.VerticalAlignment=VerticalAlignment.Bottom; printOverlay.Visibility=Visibility.Collapsed;
                        picture.Children.Add(printOverlay);
                        picture.MouseEnter += delegate { printOverlay.Visibility=Visibility.Visible; };
                        picture.MouseLeave += delegate { printOverlay.Visibility=Visibility.Collapsed; };
                    }
                    panel.Children.Add(picture);
                    var caption = AttachmentLabel("图片 · 单击查看", RuntimeAssets.ImageIcon());
                    caption.Margin = new Thickness(0, 6, 0, 0); panel.Children.Add(caption);
                    var remoteAction = RemotePrintAction(node); if (remoteAction != null) panel.Children.Add(remoteAction);
                    return panel;
                } catch (Exception error) { panel.Children.Add(new TextBlock { Text = "图片无法显示：" + error.Message, TextWrapping = TextWrapping.Wrap, MaxWidth = 280 }); }
            } else {
                string state = Attribute(node, "imageState");
                string text = state == "receiving" ? "正在接收图片…" : state == "error" ? Attribute(node, "imageError") : state == "ready" ? "图片缓存已被清理，请让对方重新发送。" : "等待图片缓存…";
                var placeholder = AttachmentLabel(text, RuntimeAssets.ImageIcon());
                placeholder.MaxWidth = 280; panel.Children.Add(placeholder);
                if (state == "receiving") {
                    long bytes;
                    if (Int64.TryParse(Attribute(node, "bytes"), out bytes) && bytes > 0) panel.Children.Add(new TextBlock { Text = FormatBytes(bytes), FontSize = 11 });
                }
            }
            if (Attribute(node, "direction") == "in" && Attribute(node, "imageState") == "error") panel.Children.Add(Button("重新接收图片", async delegate {
                if (history.Values.Any(value => Attribute(value, "imageState") == "receiving")) { Notice("另一张图片正在接收，请稍后重试。"); return; }
                await BeginImageReceive(node); messageSignature = null; UpdateConversation();
            }));
            var printAction = RemotePrintAction(node); if (printAction != null) panel.Children.Add(printAction);
            return panel;
        }
        private async void OpenImage(XElement message) {
            try {
                string path = Attribute(message, "imagePath");
                if (!images.Owns(path)) throw new IOException("图片不在本机缓存中。");
                var source = await Task.Run(() => ImageStore.Load(path, 2048));
                CreateImageWindow(path, source, message).Show();
            } catch (Exception error) { Notice("无法打开图片：" + error.Message); }
        }
        private string LocalImagePrintProfile(string quality) {
            if (remotePrint != null) {
                string binding = remotePrint.BindingPath(quality);
                if (File.Exists(binding)) return binding;
            }
            return null;
        }
        private Window CreateImageWindow(string path, BitmapSource source, XElement message) {
            var viewer = new Window { Title = "图片预览 · LanTrans", Icon = RuntimeAssets.WindowIcon(), Owner = window, Width = 820, Height = 620, MinWidth = 400, MinHeight = 320, WindowStartupLocation = WindowStartupLocation.CenterOwner, Background = Contact.Paint("#F4F7F8"), FontFamily = window.FontFamily };
            viewer.Resources = window.Resources;
            viewer.Width = Math.Min(viewer.Width, SystemParameters.WorkArea.Width);
            viewer.Height = Math.Min(viewer.Height, SystemParameters.WorkArea.Height);
            NameScope.SetNameScope(viewer, new NameScope());
            var layout = new DockPanel();
            var footer = new DockPanel { Margin = new Thickness(0, 12, 0, 0) };
            DockPanel.SetDock(footer, Dock.Bottom); layout.Children.Add(footer);
            var actions = new StackPanel { Orientation = Orientation.Horizontal, HorizontalAlignment = HorizontalAlignment.Right };
            DockPanel.SetDock(actions, Dock.Right); footer.Children.Add(actions);
            var save = Button("保存图片", async delegate {
                try {
                    string extension = Path.GetExtension(path);
                    var chooser = new Microsoft.Win32.SaveFileDialog { Title = "保存图片", FileName = Path.GetFileName(path), DefaultExt = extension, Filter = "原格式图片|*" + extension, AddExtension = true, OverwritePrompt = true };
                    if (chooser.ShowDialog(viewer) == true) await Task.Run(() => ImageStore.SaveCopy(path, chooser.FileName, true));
                } catch (Exception error) { if (viewer.IsVisible) MessageBox.Show(viewer, "保存图片失败：" + error.Message, "LanTrans", MessageBoxButton.OK, MessageBoxImage.Warning); else Notice("保存图片失败：" + error.Message); }
            });
            viewer.RegisterName("SaveImageButton", save);
            var printStatus = new TextBlock { Text = Path.GetFileName(path), TextTrimming = TextTrimming.CharacterEllipsis, VerticalAlignment = VerticalAlignment.Center, Margin = new Thickness(0, 0, 12, 0), Foreground = Contact.Paint("#55716B") };
            bool outgoing = message != null && Attribute(message, "direction") == "out";
            string messageId = message == null ? "" : Attribute(message, "id");
            bool busy = false, localSubmitted = false;
            var print = Button("打印", null);
            print.Content = new Image { Source = RuntimeAssets.PrintIcon(), Width = 22, Height = 22, Stretch = Stretch.Uniform };
            System.Windows.Automation.AutomationProperties.SetName(print, outgoing ? "请求对方打印图片" : "在本机打印图片");
            print.Padding = new Thickness(7); print.Margin = new Thickness(0, 6, 10, 0);
            viewer.RegisterName("PrintImageButton", print); actions.Children.Add(print); actions.Children.Add(save);
            Action refreshPrint = delegate {
                if (outgoing) {
                    XElement current; history.TryGetValue(messageId, out current); string reason;
                    bool ready = RemoteImagePrintReady(current, out reason);
                    if (ready && !String.Equals(Attribute(current, "imagePath"), path, StringComparison.OrdinalIgnoreCase)) { ready = false; reason = "图片缓存已变化，请重新打开图片后打印。"; }
                    print.IsEnabled = !busy && ready;
                    print.ToolTip = ready ? "请求对方打印这张图片" : reason;
                    var job = remotePrint == null ? null : remotePrint.Latest(messageId);
                    if (!busy && job != null) { printStatus.Text = RemotePrintService.Caption(job).Replace('\n', ' '); printStatus.ToolTip = printStatus.Text; }
                } else {
                    bool configured = LocalImagePrintProfile("standard") != null || LocalImagePrintProfile("high") != null;
                    bool available = !printingImage && !configuringPrint && !applyingUpdate && !quitting && !NativePhotoPrinter.IsBusy && (remotePrint == null || !remotePrint.IsSubmitting);
                    print.IsEnabled = !busy && !localSubmitted && configured && available && images.Owns(path) && File.Exists(path);
                    print.ToolTip = localSubmitted ? "已提交；如需再次打印，请重新打开图片。" : !configured ? "请先在设置的打印选项中绑定图片预设。" : !available ? "另一项打印或更新操作尚未完成，请稍候。" : "选择参数后在本机打印这张图片";
                }
            };
            print.Click += async (sender, args) => {
                args.Handled = true;
                if (busy || localSubmitted) return;
                busy = true; print.IsEnabled = false;
                int startedJob = 0; bool ownsSubmission = false;
                try {
                    if (outgoing) {
                        if (await RequestRemoteImagePrint(message, viewer)) printStatus.Text = "打印请求已发送";
                    } else {
                        if (printingImage || configuringPrint || applyingUpdate || quitting || NativePhotoPrinter.IsBusy || (remotePrint != null && remotePrint.IsSubmitting)) { printStatus.Text = "另一项打印或更新操作尚未完成，请稍候。"; return; }
                        bool standard = LocalImagePrintProfile("standard") != null, high = LocalImagePrintProfile("high") != null;
                        var choice = ChoosePrintParameters(viewer, null, standard, high); if (choice == null) return;
                        if (printingImage || configuringPrint || applyingUpdate || quitting || NativePhotoPrinter.IsBusy || (remotePrint != null && remotePrint.IsSubmitting)) throw new IOException("另一项打印或更新操作尚未完成，请稍候。");
                        string profilePath = LocalImagePrintProfile(choice.Quality);
                        if (profilePath == null) throw new IOException("所选打印预设已不可用，请重新指定。");
                        if (!images.Owns(path) || !File.Exists(path)) throw new IOException("本机图片已丢失，无法打印。");
                        printingImage = true; ownsSubmission = true; if (remotePrint != null) remotePrint.AllowSubmission = false;
                        printStatus.Text = "正在提交打印…";
                        var result = await Task.Run(() => printBackend.Submit(path, PhotoPrintProfile.Load(profilePath), choice.AutoRotate, id => { startedJob = id; }));
                        localSubmitted = true; printStatus.Text = "已加入打印队列 · 任务 " + result.JobId; printStatus.ToolTip = result.Printer;
                    }
                } catch (Exception error) {
                    if (!outgoing && startedJob > 0) { localSubmitted = true; printStatus.Text = "提交结果待核对，请检查打印队列"; }
                    else printStatus.Text = outgoing ? "打印请求未完成" : "打印提交失败";
                    printStatus.ToolTip = error.Message;
                    if (viewer.IsVisible) MessageBox.Show(viewer, error.Message, "LanTrans 打印", MessageBoxButton.OK, MessageBoxImage.Warning);
                    else Notice("打印未完成：" + error.Message);
                } finally { if (ownsSubmission) printingImage = false; busy = false; if (viewer.IsVisible) refreshPrint(); }
            };
            var printRefresh = new DispatcherTimer { Interval = TimeSpan.FromSeconds(1) };
            printRefresh.Tick += delegate { refreshPrint(); };
            viewer.Loaded += delegate { refreshPrint(); printRefresh.Start(); };
            viewer.Closed += delegate { printRefresh.Stop(); };
            refreshPrint();
            var close = Button("关闭", (sender, args) => { args.Handled = true; viewer.Close(); }); close.Margin = new Thickness(10, 6, 0, 0); viewer.RegisterName("CloseImageButton", close); actions.Children.Add(close);
            footer.Children.Add(printStatus);
            var viewport = new ZoomImage(source); viewer.RegisterName("PreviewImage", viewport.Picture); viewer.RegisterName("ImageViewport", viewport);
            viewport.ToolTip = "滚轮缩放 · 放大后按住左键拖动 · 缩回适应窗口时自动居中";
            layout.Children.Add(viewport); viewer.Content = new Border { Padding = new Thickness(16), Background = viewer.Background, Child = layout };
            viewer.PreviewKeyDown += (sender, args) => { if (args.Key == Key.Escape) { args.Handled = true; viewer.Close(); } };
            return viewer;
        }
    }
}
