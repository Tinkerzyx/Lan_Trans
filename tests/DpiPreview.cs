using System;
using System.Globalization;
using System.IO;
using System.Runtime.InteropServices;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Interop;
using System.Windows.Input;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

// Offline UI fixture: never starts the native engine or user transfers.
internal static class DpiPreview {
    private static System.Collections.Generic.IEnumerable<T> Descendants<T>(DependencyObject parent) where T : DependencyObject {
        for (int i = 0; i < VisualTreeHelper.GetChildrenCount(parent); i++) {
            var child = VisualTreeHelper.GetChild(parent, i);
            if (child is T) yield return (T)child;
            foreach (var nested in Descendants<T>(child)) yield return nested;
        }
    }
    private static void CheckScrollbars(Window owner) {
        var scroll = new ScrollViewer { HorizontalScrollBarVisibility = ScrollBarVisibility.Visible, VerticalScrollBarVisibility = ScrollBarVisibility.Visible, Content = new Border { Width = 1200, Height = 1200 } };
        var fixture = new Window { Owner = owner, Width = 320, Height = 200, ShowInTaskbar = false, Opacity = 0, Content = scroll };
        try {
            fixture.Show(); fixture.UpdateLayout();
            scroll.ScrollToHorizontalOffset(120); scroll.ScrollToVerticalOffset(160); fixture.UpdateLayout();
            if (scroll.HorizontalOffset < 119 || scroll.VerticalOffset < 159) throw new Exception("Lightweight scroll viewer does not scroll in both directions.");
            int count = 0;
            foreach (var bar in Descendants<ScrollBar>(fixture)) {
                count++;
                var track = (Track)bar.Template.FindName("PART_Track", bar);
                if (track == null || track.Maximum <= 0 || track.Thumb == null) throw new Exception("Scrollbar range/track/thumb is missing.");
                if (Math.Abs(track.Value - (bar.Orientation == Orientation.Vertical ? scroll.VerticalOffset : scroll.HorizontalOffset)) > 1) throw new Exception("Thumb position is detached from scroll offset.");
                track.Thumb.ApplyTemplate();
                var handle = (Border)track.Thumb.Template.FindName("ScrollHandle", track.Thumb);
                if (handle == null) throw new Exception("Secondary windows did not inherit the lightweight scrollbar.");
                double thickness = bar.Orientation == Orientation.Vertical ? handle.ActualWidth : handle.ActualHeight;
                if (thickness <= 0 || thickness > 4) throw new Exception("Scrollbar handle thickness is invalid: " + thickness);
                var before = (RepeatButton)bar.Template.FindName("PageBefore", bar);
                if (before.Command != (bar.Orientation == Orientation.Vertical ? ScrollBar.PageUpCommand : ScrollBar.PageLeftCommand)) throw new Exception("Scrollbar paging uses the wrong axis.");
            }
            if (count != 2) throw new Exception("Both scrollbar orientations must be exercised.");
        } finally { fixture.Close(); owner.Activate(); }
    }
    [DllImport("user32.dll")] private static extern IntPtr GetWindowDpiAwarenessContext(IntPtr window);
    [DllImport("user32.dll")] private static extern bool AreDpiAwarenessContextsEqual(IntPtr first, IntPtr second);
    [DllImport("user32.dll")] private static extern uint GetDpiForWindow(IntPtr window);
    [STAThread] private static int Main(string[] args) {
        AppContext.SetSwitch("Switch.System.Windows.DoNotScaleForDpiChanges", false);
        var app = new Application();
        app.DispatcherUnhandledException += (sender, e) => {
            if (args.Length == 2) File.WriteAllText(args[1] + ".error.txt", e.Exception.ToString());
            e.Handled = true; app.Shutdown(1);
        };
        var shell = new LanTrans.Shell(65534, true, args.Length == 2 && args[0] == "--render" ? args[1] : null);
        if (args.Length == 2 && args[0] == "--attachment-preview") app.Dispatcher.BeginInvoke(DispatcherPriority.ApplicationIdle, new Action(() => {
            var flags = System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic;
            var history = (System.Collections.Generic.Dictionary<string, System.Xml.Linq.XElement>)typeof(LanTrans.Shell).GetField("history", flags).GetValue(shell);
            var node = history["preview3"];
            node.SetElementValue("files", "Report.pdf\nAlbum\nPhoto.PNG");
            node.SetElementValue("body", "Attachment icon preview");
            if (node.Element("attachments") != null) node.Element("attachments").Remove();
            node.Add(System.Xml.Linq.XElement.Parse("<attachments><attachment name='Report.pdf' type='file'/><attachment name='Album' type='folder'/><attachment name='Photo.PNG' type='file'/></attachments>"));
            typeof(LanTrans.Shell).GetMethod("UpdateConversation", flags).Invoke(shell, null);
            typeof(LanTrans.Shell).GetMethod("Render", flags).Invoke(shell, new object[] { args[1] });
        }));
        if (args.Length == 2 && args[0] == "--interaction-preview") app.Dispatcher.BeginInvoke(DispatcherPriority.ApplicationIdle, new Action(() => {
            var window = app.MainWindow;
            var flags = System.Reflection.BindingFlags.Instance | System.Reflection.BindingFlags.NonPublic;
            var contacts = (System.Collections.Generic.Dictionary<string, LanTrans.Contact>)typeof(LanTrans.Shell).GetField("contacts", flags).GetValue(shell);
            for (int i = 1; i <= 35; i++) {
                string id = "layout-preview-" + i;
                contacts.Add(id, new LanTrans.Contact { Id = id, Name = "Design team " + i.ToString("00"), Address = "192.0.2." + i, Group = "Preview", Online = true });
            }
            typeof(LanTrans.Shell).GetMethod("UpdateContacts", flags).Invoke(shell, new object[] { true });
            window.UpdateLayout();
            var list = (ListBox)window.FindName("ContactList");
            var root = (FrameworkElement)window.Content;
            ScrollBar scrollbar = null;
            foreach (var candidate in Descendants<ScrollBar>(list)) if (candidate.Orientation == Orientation.Vertical) scrollbar = candidate;
            if (scrollbar == null || !scrollbar.IsVisible) throw new Exception("Contact overflow did not expose its scrollbar.");
            var track = (Track)scrollbar.Template.FindName("PART_Track", scrollbar);
            var grip = (Border)track.Thumb.Template.FindName("ScrollHandle", track.Thumb);
            double edge = ((Grid)root).ColumnDefinitions[0].ActualWidth - 1;
            double actual = grip.TranslatePoint(new Point(grip.ActualWidth, 0), root).X;
            if (Math.Abs(edge - actual) > 1) throw new Exception("Contact thumb is inset from the sidebar edge: " + actual + " vs " + edge);
            var first = (ListBoxItem)list.ItemContainerGenerator.ContainerFromIndex(0);
            var contact = (Border)first.Template.FindName("ContactSurface", first);
            double leftGap = contact.TranslatePoint(new Point(), root).X;
            double rightGap = edge - contact.TranslatePoint(new Point(contact.ActualWidth, 0), root).X;
            if (Math.Abs(leftGap - rightGap) > 1) throw new Exception("Contact margins differ with a visible scrollbar: " + leftGap + " vs " + rightGap);
            var viewer = (ScrollViewer)list.Template.FindName("PART_ScrollViewer", list);
            double oldTop = first.TranslatePoint(new Point(), root).Y;
            viewer.ScrollToVerticalOffset(7); window.UpdateLayout();
            double pixelOffset = viewer.VerticalOffset;
            double displacement = oldTop - first.TranslatePoint(new Point(), root).Y;
            double pixelTolerance = 0.5 / VisualTreeHelper.GetDpi(window).DpiScaleY + 0.01;
            if (Math.Abs(pixelOffset - 7) > pixelTolerance || Math.Abs(displacement - pixelOffset) > pixelTolerance) throw new Exception("Contact scrolling snaps to an item instead of a pixel offset: " + pixelOffset + "/" + displacement);
            viewer.RaiseEvent(new MouseWheelEventArgs(Mouse.PrimaryDevice, Environment.TickCount, -120) { RoutedEvent = Mouse.MouseWheelEvent });
            window.UpdateLayout();
            double wheelDelta = viewer.VerticalOffset - pixelOffset;
            if (wheelDelta <= 0 || Math.Abs(wheelDelta / first.ActualHeight - Math.Round(wheelDelta / first.ActualHeight)) < 0.01)
                throw new Exception("Mouse wheel does not produce pixel-based partial-row scrolling: " + wheelDelta);
            viewer.ScrollToVerticalOffset(0); viewer.VerticalScrollBarVisibility = ScrollBarVisibility.Hidden; window.UpdateLayout();
            first = (ListBoxItem)list.ItemContainerGenerator.ContainerFromIndex(0);
            contact = (Border)first.Template.FindName("ContactSurface", first);
            double hiddenLeft = contact.TranslatePoint(new Point(), root).X;
            double hiddenRight = edge - contact.TranslatePoint(new Point(contact.ActualWidth, 0), root).X;
            if (Math.Abs(hiddenLeft - hiddenRight) > 1 || Math.Abs(hiddenLeft - leftGap) > 1 || Math.Abs(hiddenRight - rightGap) > 1)
                throw new Exception("Contact margins shift when the scrollbar is hidden.");
            viewer.VerticalScrollBarVisibility = ScrollBarVisibility.Auto; viewer.ScrollToVerticalOffset(7); window.UpdateLayout();
            var button = (Button)window.FindName("FileButton");
            var backing = (Border)button.Template.FindName("HoverUnderlay", button);
            if (backing == null) throw new Exception("Square hover backing is missing.");
            // Show the template's hover layer without moving the user's pointer.
            backing.Opacity = 1;
            var visual = (FrameworkElement)window.Content;
            var dpi = VisualTreeHelper.GetDpi(visual);
            var bitmap = new RenderTargetBitmap((int)Math.Ceiling(visual.ActualWidth * dpi.DpiScaleX), (int)Math.Ceiling(visual.ActualHeight * dpi.DpiScaleY), 96 * dpi.DpiScaleX, 96 * dpi.DpiScaleY, PixelFormats.Pbgra32);
            bitmap.Render(visual);
            var png = new PngBitmapEncoder(); png.Frames.Add(BitmapFrame.Create(bitmap));
            using (var output = File.Create(args[1])) png.Save(output);
            File.WriteAllText(args[1] + ".txt", "PASS sidebar thumb right edge=" + actual + ", sidebar inner right edge=" + edge + "; visible contact left/right gaps=" + leftGap + "/" + rightGap + "; hidden gaps=" + hiddenLeft + "/" + hiddenRight + "; pixel offset=" + pixelOffset + ", content displacement=" + displacement + ", wheel delta=" + wheelDelta + "; rounded hover layer illustrated using the actual FileButton template.");
            app.Shutdown();
        }));
        if (args.Length == 2 && args[0] == "--dpi-report") app.Dispatcher.BeginInvoke(DispatcherPriority.ApplicationIdle, new Action(() => {
            var window = app.MainWindow;
            var handle = new WindowInteropHelper(window).Handle;
            if (!AreDpiAwarenessContextsEqual(GetWindowDpiAwarenessContext(handle), new IntPtr(-4)))
                throw new Exception("Window is not PerMonitorV2 aware.");
            var dpi = VisualTreeHelper.GetDpi(window);
            uint nativeDpi = GetDpiForWindow(handle);
            if (Math.Abs(nativeDpi - 96 * dpi.DpiScaleX) > 0.01 || Math.Abs(nativeDpi - 96 * dpi.DpiScaleY) > 0.01)
                throw new Exception("WPF rendering DPI differs from the native window DPI.");
            if (!window.UseLayoutRounding || !window.SnapsToDevicePixels) throw new Exception("Layout pixel alignment is disabled.");
            CheckScrollbars(window);
            var visual = (FrameworkElement)window.Content;
            visual.UpdateLayout();
            string directory = Path.GetDirectoryName(Path.GetFullPath(args[1]));
            foreach (double scale in new[] { 1.0, 1.25, 1.5, 2.0 }) {
                var bitmap = new RenderTargetBitmap((int)Math.Ceiling(visual.ActualWidth * scale), (int)Math.Ceiling(visual.ActualHeight * scale), 96 * scale, 96 * scale, PixelFormats.Pbgra32);
                bitmap.Render(visual);
                var png = new PngBitmapEncoder(); png.Frames.Add(BitmapFrame.Create(bitmap));
                using (var output = File.Create(Path.Combine(directory, "render-" + (int)(96 * scale) + "dpi.png"))) png.Save(output);
            }
            File.WriteAllText(args[1], "PASS window awareness=PerMonitorV2; nativeDpi=" + nativeDpi + "; WPF scale=" + dpi.DpiScaleX.ToString(CultureInfo.InvariantCulture) + "; layout pixel alignment enabled; global vertical/horizontal lightweight scrollbar range, thumb, offset and paging checks passed; 96/120/144/192 DPI offscreen renders completed.\r\nOffscreen renders do not establish physical mixed-monitor movement acceptance.");
            app.Shutdown();
        }));
        return app.Run();
    }
}
