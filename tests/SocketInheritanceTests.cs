using System;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Xml.Linq;
using System.Threading;
using LanTrans.Distribution;

internal static class SocketInheritanceTests {
    [DllImport("LanTrans.Engine.dll", CallingConvention=CallingConvention.Cdecl)] private static extern IntPtr LT_Start(int port);
    [DllImport("LanTrans.Engine.dll", CallingConvention=CallingConvention.Cdecl)] private static extern IntPtr LT_Stop();
    [DllImport("LanTrans.Engine.dll", CallingConvention=CallingConvention.Cdecl)] private static extern void LT_Free(IntPtr value);
    [DllImport("kernel32.dll",SetLastError=true)] private static extern bool SetHandleInformation(IntPtr handle,uint mask,uint flags);
    private static void Result(IntPtr value) { try { var xml=XElement.Parse(Marshal.PtrToStringAnsi(value)); if((string)xml.Attribute("ok")!="1") throw new Exception(xml.ToString()); } finally { LT_Free(value); } }
    private static bool Free(int port) {
        try { using(var udp=new Socket(AddressFamily.InterNetwork,SocketType.Dgram,ProtocolType.Udp)) using(var tcp=new Socket(AddressFamily.InterNetwork,SocketType.Stream,ProtocolType.Tcp)) {
            udp.ExclusiveAddressUse=true; tcp.ExclusiveAddressUse=true;
            udp.Bind(new IPEndPoint(IPAddress.Any,port)); tcp.Bind(new IPEndPoint(IPAddress.Any,port)); return true;
        }} catch(SocketException) { return false; }
    }
    private static int Main(string[] args) {
        if(args.Length>0&&args[0]=="--hold") { Console.ReadLine(); return 0; }
        if(args.Length==2&&args[0]=="--hold-file") { var timeout=Stopwatch.StartNew();while(!File.Exists(args[1])&&timeout.Elapsed<TimeSpan.FromSeconds(15)) Thread.Sleep(50);return 0; }
        Process child=null;
        try {
            int port; using(var probe=new Socket(AddressFamily.InterNetwork,SocketType.Stream,ProtocolType.Tcp)) { probe.Bind(new IPEndPoint(IPAddress.Any,0));port=((IPEndPoint)probe.LocalEndPoint).Port; }
            Result(LT_Start(port));
            child=Process.Start(new ProcessStartInfo(Process.GetCurrentProcess().MainModule.FileName,"--hold") { UseShellExecute=false,CreateNoWindow=true,RedirectStandardInput=true });
            Result(LT_Stop());
            bool free=Free(port); Console.WriteLine("helper alive="+!child.HasExited+", UDP/TCP port released="+free);
            bool baseline=Array.IndexOf(args,"--expect-inherited")>=0;
            if(free==baseline) throw new Exception(baseline?"Expected the baseline inheritance bug":"The helper inherited the engine sockets");
            child.StandardInput.WriteLine("exit"); if(!child.WaitForExit(5000)) throw new Exception("Test helper did not exit");
            if(!Free(port)) throw new Exception("Port not released after helper exit");
            Console.WriteLine(baseline?"REPRODUCED: updater inherits native UDP/TCP sockets, keeping the port occupied after engine stop":"PASS native UDP/TCP sockets released while update helper remains alive");
            if(!baseline) CheckPrivateHelper();return 0;
        } catch(Exception error) {Console.Error.WriteLine(error);return 1;}
        finally { if(child!=null) {if(!child.HasExited) {child.Kill();child.WaitForExit(5000);} child.Dispose();} LT_Stop(); }
    }
    private static void CheckPrivateHelper() {
        string marker=Path.Combine(AppDomain.CurrentDomain.BaseDirectory,Guid.NewGuid().ToString("N")+".stop"); Process child=null;
        try {
            int port;
            using(var udp=new Socket(AddressFamily.InterNetwork,SocketType.Dgram,ProtocolType.Udp)) {
                udp.Bind(new IPEndPoint(IPAddress.Any,0));port=((IPEndPoint)udp.LocalEndPoint).Port;
                if(!SetHandleInformation(udp.Handle,1,1)) throw new Exception("Could not mark test socket inheritable");
                child=Process.GetProcessById(UpdateProcess.Start(Process.GetCurrentProcess().MainModule.FileName,"--hold-file \""+marker+"\""));
            }
            if(child.HasExited||!Free(port)) throw new Exception("UpdateProcess inherited an explicitly inheritable socket");
            File.WriteAllText(marker,"stop");if(!child.WaitForExit(5000)) throw new Exception("Private helper failed to exit");
            Console.WriteLine("PASS update helper starts without inheriting even explicitly inheritable parent sockets");
        } finally {if(child!=null) {if(!child.HasExited){child.Kill();child.WaitForExit(5000);}child.Dispose();}if(File.Exists(marker))File.Delete(marker);}
    }
}
