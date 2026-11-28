using System;
using System.IO;
using System.Linq;
using System.Reflection;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;
using System.Xml.Linq;

internal static class ImagePeerHost {
    [STAThread]
    private static int Main(string[] arguments) {
        var app = new Application { ShutdownMode = ShutdownMode.OnExplicitShutdown };
        string report = arguments[1];
        app.DispatcherUnhandledException += (sender, error) => {
            File.WriteAllText(report + ".error", error.Exception.ToString()); error.Handled = true; app.Shutdown(1);
        };
        var shell = new LanTrans.Shell(Int32.Parse(arguments[0]), false, null);
        var flags = BindingFlags.Instance | BindingFlags.NonPublic;
        var engine = (LanTrans.NativeEngine)typeof(LanTrans.Shell).GetField("core", flags).GetValue(shell);
        var timer = new DispatcherTimer { Interval = TimeSpan.FromMilliseconds(250) };
        bool inspecting = false, announced = false;
        timer.Tick += async delegate {
            if (!engine.IsRunning || inspecting) return;
            if (!announced) {
                var state = await engine.Snapshot();
                new XElement("peer", new XAttribute("phase", "ready"), new XAttribute("deviceId", (string)state.Attribute("deviceId"))).Save(report);
                announced = true;
            }
            var history = (System.Collections.Generic.Dictionary<string, XElement>)typeof(LanTrans.Shell).GetField("history", flags).GetValue(shell);
            var images = history.Values.Where(node => (string)node.Attribute("direction") == "in" && (string)node.Attribute("kind") == "image").ToList();
            if (images.Count < 2 || images.Any(node => (string)node.Attribute("imageState") != "ready")) return;
            inspecting = true;
            try {
                var snapshot = await engine.Snapshot();
                if ((string)snapshot.Attribute("appVersion") != LanTrans.ProductVersion.Number || app.MainWindow.Title != LanTrans.ProductVersion.Title) throw new InvalidOperationException("UI and engine version mismatch.");
                if (images.Any(node => (string)node.Attribute("encrypted") != "1")) throw new InvalidOperationException("Real peer messages must exercise encrypted transfer.");
                var ordinary = history.Values.Single(node => (string)node.Element("body") == "mixed ordinary attachment");
                if ((string)ordinary.Attribute("transfer") != "offered" || ordinary.Attribute("imagePath") != null) throw new InvalidOperationException("Normal mixed attachment was downloaded automatically.");
                var contacts = (ListBox)app.MainWindow.FindName("ContactList");
                string id = (string)images[0].Attribute("peer");
                contacts.SelectedItem = contacts.Items.Cast<LanTrans.Contact>().First(contact => contact.Id == id);
                app.MainWindow.UpdateLayout();
                var panel = (StackPanel)app.MainWindow.FindName("MessagePanel");
                var buttons = Descendants(panel).OfType<Button>().Where(button => button.Content is Image).ToList();
                if (buttons.Count != 2) throw new InvalidOperationException("Both received pictures must be visible as actual clickable thumbnails.");
                Render(app.MainWindow, arguments[2]);
                buttons[0].RaiseEvent(new RoutedEventArgs(Button.ClickEvent));
                Window viewer = null;
                for (int attempt = 0; attempt < 60 && viewer == null; attempt++) { await Task.Delay(30); viewer = app.Windows.Cast<Window>().FirstOrDefault(window => window.FindName("SaveImageButton") != null); }
                if (viewer == null || !viewer.IsVisible || viewer.Icon == null) throw new InvalidOperationException("Actual receiver thumbnail did not open an independent viewer.");
                viewer.Close();
                if (!app.MainWindow.IsVisible || !engine.IsRunning || app.Dispatcher.HasShutdownStarted) throw new InvalidOperationException("Closing the actual receiver's image viewer must keep its main window and engine running.");
                string path = (string)images[0].Attribute("imagePath");
                LanTrans.ImageStore.SaveCopy(path, arguments[3], false);
                new XElement("peer", new XAttribute("phase", "complete"), new XAttribute("title", app.MainWindow.Title), new XAttribute("images", buttons.Count), images.Select(node => new XElement(node))).Save(report);
                timer.Stop(); app.Shutdown(0);
            } catch (Exception error) { File.WriteAllText(report + ".error", error.ToString()); timer.Stop(); app.Shutdown(1); }
        };
        timer.Start();
        return app.Run();
    }
    private static System.Collections.Generic.IEnumerable<DependencyObject> Descendants(DependencyObject parent) {
        for (int index = 0; index < VisualTreeHelper.GetChildrenCount(parent); index++) {
            var child = VisualTreeHelper.GetChild(parent, index); yield return child;
            foreach (var nested in Descendants(child)) yield return nested;
        }
    }
    private static void Render(Window window, string path) {
        window.UpdateLayout(); var visual = (FrameworkElement)window.Content;
        var bitmap = new RenderTargetBitmap((int)visual.ActualWidth, (int)visual.ActualHeight, 96, 96, PixelFormats.Pbgra32); bitmap.Render(visual);
        var encoder = new PngBitmapEncoder(); encoder.Frames.Add(BitmapFrame.Create(bitmap));
        using (var file = File.Create(path)) encoder.Save(file);
    }
}
