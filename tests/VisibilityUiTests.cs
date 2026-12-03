using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Controls.Primitives;
using System.Windows.Media;
using System.Windows.Media.Imaging;
using System.Windows.Threading;

internal static class VisibilityUiTests {
    static void Require(bool value,string reason) { if(!value)throw new Exception(reason); }
    static void Render(Window window,string path) {
        window.UpdateLayout();var visual=(FrameworkElement)window.Content;
        var bitmap=new RenderTargetBitmap((int)visual.ActualWidth,(int)visual.ActualHeight,96,96,PixelFormats.Pbgra32);
        bitmap.Render(visual);var encoder=new PngBitmapEncoder();encoder.Frames.Add(BitmapFrame.Create(bitmap));
        using(var file=File.Create(path))encoder.Save(file);
    }
    static async Task Until(Func<bool> predicate) {
        var clock=Stopwatch.StartNew();while(!predicate()){if(clock.Elapsed.TotalSeconds>8)throw new Exception("UI state did not settle");await Task.Delay(20);}
    }
    static async Task Check(Window window,LanTrans.NativeEngine engine,string output) {
        var selector=(ComboBox)window.FindName("VisibilitySelector");var settings=(Button)window.FindName("SettingsButton");
        var status=(TextBlock)window.FindName("ConnectionLabel");var input=(TextBox)window.FindName("MessageInput");
        window.UpdateLayout();
        var top=selector.TransformToAncestor(window).Transform(new Point());
        var bottom=settings.TransformToAncestor(window).Transform(new Point());
        Require(top.Y<100 && bottom.Y>window.ActualHeight-120,"Status belongs at top; settings at sidebar bottom");
        Require(top.X+selector.ActualWidth<244,"Status dropdown fits sidebar");
        Require(selector.SelectedIndex==0 && selector.IsEnabled,"Startup uses confirmed online state");
        Require((string)(await engine.Snapshot()).Attribute("visible")=="1","Real native startup visibility");
        Render(window,Path.Combine(output,"windows-online.png"));
        selector.IsDropDownOpen=true;
        var popup=(Popup)selector.Template.FindName("PART_Popup",selector);
        await Until(()=>popup.IsOpen && ((FrameworkElement)popup.Child).ActualHeight>0);
        var menu=(FrameworkElement)popup.Child;menu.UpdateLayout();
        var menuBitmap=new RenderTargetBitmap((int)Math.Ceiling(menu.ActualWidth),(int)Math.Ceiling(menu.ActualHeight),96,96,PixelFormats.Pbgra32);
        var drawing=new DrawingVisual();using(var context=drawing.RenderOpen())context.DrawRectangle(new VisualBrush(menu),null,new Rect(0,0,menu.ActualWidth,menu.ActualHeight));
        menuBitmap.Render(drawing);var menuEncoder=new PngBitmapEncoder();menuEncoder.Frames.Add(BitmapFrame.Create(menuBitmap));
        using(var file=File.Create(Path.Combine(output,"windows-status-menu.png")))menuEncoder.Save(file);
        Require(selector.ItemContainerGenerator.ContainerFromIndex(0) is ComboBoxItem,"Custom menu retains selectable items");
        selector.IsDropDownOpen=false;
        input.Text="未发送的测试草稿 👋";
        selector.SelectedIndex=1;
        await Until(()=>selector.IsEnabled && status.Text.Contains("隐身"));
        Require((string)(await engine.Snapshot()).Attribute("visible")=="0","Dropdown changes actual engine visibility");
        Require(input.Text=="未发送的测试草稿 👋","Changing presence keeps composer");
        Render(window,Path.Combine(output,"windows-hidden.png"));
        window.Width=window.MinWidth;window.Height=window.MinHeight;window.UpdateLayout();
        var compactTop=selector.TransformToAncestor(window).Transform(new Point());
        var compactBottom=settings.TransformToAncestor(window).Transform(new Point());
        Require(compactTop.Y+selector.ActualHeight<compactBottom.Y && compactBottom.Y+settings.ActualHeight<window.ActualHeight,"Minimum size retains both controls");
        Render(window,Path.Combine(output,"windows-hidden-minimum.png"));
        selector.SelectedIndex=0;
        await Until(()=>selector.IsEnabled && status.Text=="● 局域网已就绪");
        Require((string)(await engine.Snapshot()).Attribute("visible")=="1","Online restore reaches real engine");
        // Exercise the moved settings button through its actual routed event.
        bool opened=false;
        var close=new DispatcherTimer{Interval=TimeSpan.FromMilliseconds(50)};
        close.Tick+=delegate{foreach(Window dialog in Application.Current.Windows){if(dialog!=window && dialog.Title.StartsWith("LanTrans 设置")){opened=true;close.Stop();dialog.Close();break;}}};
        close.Start();settings.RaiseEvent(new RoutedEventArgs(Button.ClickEvent));close.Stop();
        Require(opened,"Moved button retains settings dialog action");
        await engine.Stop();
        selector.SelectedIndex=1;
        Require(selector.SelectedIndex==0 && !selector.IsEnabled,"Stopped engine cannot show uncommitted hidden state");
        Console.WriteLine("PASS real WPF top state/bottom settings, minimum size, actual visibility switch, draft preservation and settings action");
    }
    [STAThread] static int Main(string[] args) {
        var app=new Application{ShutdownMode=ShutdownMode.OnExplicitShutdown};int result=1;
        app.DispatcherUnhandledException+=(sender,e)=>{File.WriteAllText(Path.Combine(args[1],"error.txt"),e.Exception.ToString());e.Handled=true;app.Shutdown(1);};
        var shell=new LanTrans.Shell(Int32.Parse(args[0]),false,null);
        var engine=(LanTrans.NativeEngine)typeof(LanTrans.Shell).GetField("core",BindingFlags.Instance|BindingFlags.NonPublic).GetValue(shell);
        var timer=new DispatcherTimer{Interval=TimeSpan.FromMilliseconds(80)};int ticks=0;
        timer.Tick+=async delegate{
            if(++ticks>150){timer.Stop();File.WriteAllText(Path.Combine(args[1],"error.txt"),"Startup timeout");app.Shutdown(1);return;}
            var window=app.MainWindow;if(!engine.IsRunning||!((ComboBox)window.FindName("VisibilitySelector")).IsEnabled)return;
            timer.Stop();
            try{await Check(window,engine,args[1]);result=0;}catch(Exception e){File.WriteAllText(Path.Combine(args[1],"error.txt"),e.ToString());}
            try{await engine.Stop();}catch(Exception e){result=1;File.WriteAllText(Path.Combine(args[1],"error.txt"),e.ToString());}
            app.Shutdown(result);
        };
        timer.Start();app.Run();return result;
    }
}
