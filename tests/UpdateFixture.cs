using System;
using System.Diagnostics;
using System.IO;
using System.Threading;
using System.Xml.Linq;
using System.Runtime.InteropServices;
using LanTrans.Distribution;
#if OLD
[assembly: System.Reflection.AssemblyFileVersion("0.1.8.0")]
[assembly: System.Reflection.AssemblyInformationalVersion("0.1.8")]
#else
[assembly: System.Reflection.AssemblyFileVersion("0.1.9.0")]
[assembly: System.Reflection.AssemblyInformationalVersion("0.1.9")]
#endif
internal static class UpdateFixture {
    [DllImport("LanTrans.Engine.dll",CallingConvention=CallingConvention.Cdecl)] private static extern IntPtr LT_Start(int port);
    [DllImport("LanTrans.Engine.dll",CallingConvention=CallingConvention.Cdecl)] private static extern IntPtr LT_Stop();
    [DllImport("LanTrans.Engine.dll",CallingConvention=CallingConvention.Cdecl)] private static extern void LT_Free(IntPtr value);
    private static bool running;
    private static void Start(int port) { IntPtr value=LT_Start(port); try { if((string)XElement.Parse(Marshal.PtrToStringAnsi(value)).Attribute("ok")!="1") throw new Exception("Real update fixture could not bind its UDP/TCP port"); running=true; } finally {LT_Free(value);} }
    private static void Stop() { if(running) { LT_Free(LT_Stop()); running=false; } }
    private static void Main(string[] args) {
        try { Run(args); } finally {Stop();}
    }
    private static void Run(string[] args) {
        if (args.Length >= 3 && args[0] == "--parent") {
            int port=Int32.Parse(args[2]); Start(port);
            using (var process = Process.GetCurrentProcess()) new XElement("update", new XAttribute("pid", process.Id), new XAttribute("started", process.StartTime.ToUniversalTime().Ticks), new XAttribute("port", port)).Save(Path.Combine(args[1], "request.tmp"));
            File.Move(Path.Combine(args[1], "request.tmp"), Path.Combine(args[1], "request.xml"));
            if(args.Length==5) UpdateProcess.Start(args[3],"--fixture-apply \""+args[4]+"\" \""+Path.Combine(args[1],"request.xml")+"\"");
            var deadline = DateTime.UtcNow.AddSeconds(20);
            while (DateTime.UtcNow < deadline && !File.Exists(Path.Combine(args[1], "ready"))) Thread.Sleep(50);
            Stop(); Thread.Sleep(200);
            return;
        }
        for(int i=0;i+1<args.Length;i++) if(args[i]=="--port") Start(Int32.Parse(args[i+1]));
#if OLD
        if (Array.IndexOf(args, "--start-hidden") >= 0) File.WriteAllText(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "started-hidden"), "started-hidden");
        File.WriteAllText(Path.Combine(AppDomain.CurrentDomain.BaseDirectory, "restored"), "restored");
#elif !FAIL_HEALTH
        for (int index = 0; index + 1 < args.Length; index++) if (args[index] == "--update-health") {
            new XElement("healthy", new XAttribute("version", "0.1.9"), new XAttribute("pid", Process.GetCurrentProcess().Id)).Save(args[index + 1] + ".tmp");
            File.Move(args[index + 1] + ".tmp", args[index + 1]);
            Thread.Sleep(1000); return;
        }
#endif
    }
}
