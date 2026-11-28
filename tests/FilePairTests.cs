using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Net;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Xml.Linq;

internal static class FilePairTests {
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate IntPtr Start(int port);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate IntPtr None();
    [UnmanagedFunctionPointer(CallingConvention.Cdecl,CharSet=CharSet.Unicode)] private delegate IntPtr Two(string a,string b);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl,CharSet=CharSet.Unicode)] private delegate IntPtr Discover(string a,int b);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl,CharSet=CharSet.Unicode)] private delegate IntPtr Send(string peer,string body,[MarshalAs(UnmanagedType.LPArray,ArraySubType=UnmanagedType.LPWStr,SizeParamIndex=3)]string[] paths,int count);
    [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate void Free(IntPtr p);
    [DllImport("kernel32.dll",CharSet=CharSet.Unicode)] private static extern IntPtr LoadLibrary(string name);
    [DllImport("kernel32.dll")] private static extern IntPtr GetProcAddress(IntPtr module,string name);
    private sealed class Api {
        internal IntPtr Module; internal Api(string file){Module=LoadLibrary(file);if(Module==IntPtr.Zero)throw new Exception("Load engine failed");}
        private T Get<T>(string name)where T:class{return (T)(object)Marshal.GetDelegateForFunctionPointer(GetProcAddress(Module,name),typeof(T));}
        internal XElement Call(XElement command){IntPtr p;string op=(string)command.Attribute("op");
            if(op=="start")p=Get<Start>("LT_Start")((int)command.Attribute("port"));
            else if(op=="state")p=Get<None>("LT_GetSnapshot")();
            else if(op=="stop")p=Get<None>("LT_Stop")();
            else if(op=="discover")p=Get<Discover>("LT_Discover")("127.0.0.1",(int)command.Attribute("port"));
            else if(op=="receive")p=Get<Two>("LT_ReceiveFiles")((string)command.Attribute("id"),(string)command.Attribute("path"));
            else {var paths=command.Elements("path").Select(n=>n.Value).ToArray();p=Get<Send>("LT_SendMessage")((string)command.Attribute("peer"),(string)command.Attribute("body"),paths,paths.Length);}
            try {int count=0;while(Marshal.ReadByte(p,count)!=0)count++;var bytes=new byte[count];Marshal.Copy(p,bytes,0,count);var result=XElement.Parse(Encoding.UTF8.GetString(bytes));if((string)result.Attribute("ok")=="0")throw new Exception(result.ToString());return result;}finally{Get<Free>("LT_Free")(p);}
        }
    }
    private sealed class Peer:IDisposable {
        internal Process Process; internal Peer(string dll,int port){Process=System.Diagnostics.Process.Start(new ProcessStartInfo(System.Diagnostics.Process.GetCurrentProcess().MainModule.FileName,"--peer \""+dll+"\" "+port){UseShellExecute=false,CreateNoWindow=true,RedirectStandardInput=true,RedirectStandardOutput=true});Read();}
        private XElement Read(){var read=Process.StandardOutput.ReadLineAsync();if(!read.Wait(15000))throw new Exception("Peer timed out");return XElement.Parse(Encoding.UTF8.GetString(Convert.FromBase64String(read.Result)));}
        internal XElement Call(XElement command){Process.StandardInput.WriteLine(command.ToString(SaveOptions.DisableFormatting));Process.StandardInput.Flush();return Read();}
        public void Dispose(){Process.StandardInput.Close();if(!Process.WaitForExit(10000)){Process.Kill();Process.WaitForExit(5000);}Process.Dispose();}
    }
    private static int Port(){var probe=new TcpListener(IPAddress.Any,0);probe.Start();int p=((IPEndPoint)probe.LocalEndpoint).Port;probe.Stop();return p;}
    private static XElement Command(string op){return new XElement("c",new XAttribute("op",op));}
    private static XElement Wait(Func<XElement> condition){var clock=Stopwatch.StartNew();while(clock.Elapsed.TotalSeconds<20){var found=condition();if(found!=null)return found;Thread.Sleep(30);}throw new Exception("File transfer timed out");}
    private static XElement Message(XElement state,string body,string direction){return state.Element("messages").Elements("message").FirstOrDefault(n=>(string)n.Attribute("direction")==direction&&(string)n.Element("body")==body);}
    private static int Main(string[] args){
        // Process.StandardInput uses this encoding. A UTF-8 BOM breaks the peer's XML line protocol.
        Console.InputEncoding = new UTF8Encoding(false);
        Console.OutputEncoding = new UTF8Encoding(false);
        if(args[0]=="--peer"){var api=new Api(args[1]);api.Call(new XElement("c",new XAttribute("op","start"),new XAttribute("port",args[2])));Console.WriteLine(Convert.ToBase64String(Encoding.UTF8.GetBytes("<ready/>")));try{string line;while((line=Console.ReadLine())!=null)Console.WriteLine(Convert.ToBase64String(Encoding.UTF8.GetBytes(api.Call(XElement.Parse(line)).ToString(SaveOptions.DisableFormatting))));}finally{api.Call(Command("stop"));}return 0;}
        try{Run(args);return 0;}catch(Exception error){Console.Error.WriteLine(error);return 1;}
    }
    private static void Run(string[] args){var api=new Api(args[0]);int a=Port(),b=Port();while(a==b)b=Port();api.Call(new XElement("c",new XAttribute("op","start"),new XAttribute("port",a)));
        try{using(var peer=new Peer(args[1],b)){
            api.Call(new XElement("c",new XAttribute("op","discover"),new XAttribute("port",b)));peer.Call(new XElement("c",new XAttribute("op","discover"),new XAttribute("port",a)));
            string me=(string)api.Call(Command("state")).Attribute("deviceId"),other=(string)peer.Call(Command("state")).Attribute("deviceId");
            Wait(()=>api.Call(Command("state")).Element("hosts").Elements().FirstOrDefault(n=>(string)n.Attribute("id")==other));Wait(()=>peer.Call(Command("state")).Element("hosts").Elements().FirstOrDefault(n=>(string)n.Attribute("id")==me));
            string root=args[2];Directory.CreateDirectory(root);
            foreach(bool reverse in new[]{false,true})foreach(int count in new[]{1,3,5}){
                Func<XElement,XElement> sender=reverse?(Func<XElement,XElement>)peer.Call:api.Call,receiver=reverse?(Func<XElement,XElement>)api.Call:peer.Call;
                string source=Path.Combine(root,"source-"+reverse+"-"+count),dest=Path.Combine(root,"received-"+reverse+"-"+count);Directory.CreateDirectory(source);Directory.CreateDirectory(dest);
                var files=Enumerable.Range(0,count).Select(i=>Path.Combine(source,"文件"+i+".bin")).ToArray();
                for(int i=0;i<count;i++)File.WriteAllBytes(files[i],Enumerable.Range(0,1024*1024+i*103).Select(n=>(byte)(n%251)).ToArray());
                if(count==5) { File.WriteAllBytes(files[0],new byte[0]); File.WriteAllBytes(files[1],Enumerable.Range(0,25*1024*1024).Select(n=>(byte)(n%251)).ToArray()); }
                string folder=Path.Combine(source,"资料夹");
                if(count==5) { Directory.CreateDirectory(Path.Combine(folder,"空目录"));Directory.CreateDirectory(Path.Combine(folder,"子目录"));File.WriteAllText(Path.Combine(folder,"子目录","说明.txt"),"mixed folder bytes");File.WriteAllBytes(Path.Combine(folder,"空文件.bin"),new byte[0]); }
                var paths=count==5?files.Concat(new[]{folder}).ToArray():files;
                string body="ordinary-files-"+reverse+"-"+count;
                sender(new XElement("c",new XAttribute("op","send"),new XAttribute("peer",reverse?me:other),new XAttribute("body",body),paths.Select(f=>new XElement("path",f))));
                var offered=Wait(()=>Message(receiver(Command("state")),body,"in"));
                receiver(new XElement("c",new XAttribute("op","receive"),new XAttribute("id",(string)offered.Attribute("id")),new XAttribute("path",dest)));
                var completed=Wait(()=>{var n=Message(receiver(Command("state")),body,"in");if((string)n.Attribute("transfer")=="error")throw new Exception("Receiver failed: "+n);return (string)n.Attribute("transfer")=="complete"?n:null;});
                long expected=paths.Sum(p=>Directory.Exists(p)?Directory.GetFiles(p,"*",SearchOption.AllDirectories).Sum(f=>new FileInfo(f).Length):new FileInfo(p).Length); if((long?)offered.Attribute("totalBytes")!=expected || (long?)completed.Attribute("totalBytes")!=expected || (long?)completed.Attribute("bytes")!=expected)throw new Exception("Wrong receiver total/progress: "+completed);
                foreach(string file in files)if(!File.Exists(Path.Combine(dest,Path.GetFileName(file)))||!File.ReadAllBytes(file).SequenceEqual(File.ReadAllBytes(Path.Combine(dest,Path.GetFileName(file)))))throw new Exception("False complete or wrong file bytes: "+file);
                if(count==5) { var saved=Path.Combine(dest,"资料夹");if(!Directory.Exists(Path.Combine(saved,"空目录")) || File.ReadAllText(Path.Combine(saved,"子目录","说明.txt"))!="mixed folder bytes" || new FileInfo(Path.Combine(saved,"空文件.bin")).Length!=0)throw new Exception("Mixed folder was not saved correctly"); }
                Wait(()=>{var n=Message(sender(Command("state")),body,"out");return (string)n.Attribute("transfer")=="complete"?n:null;});
                var sent=Message(sender(Command("state")),body,"out"); if((long?)sent.Attribute("totalBytes")!=expected || (long?)sent.Attribute("bytes")!=expected)throw new Exception("Wrong sender progress: "+sent); Console.WriteLine("PASS actual encrypted engines transfer "+count+" ordinary files, reverse="+reverse+", with exact bytes and both completion states");
            }
            // Source disappears after offering it: the receiver must fail, never save a fake empty file.
            string missing=Path.Combine(root,"missing.bin"),failedDest=Path.Combine(root,"missing-received");File.WriteAllText(missing,"original");Directory.CreateDirectory(failedDest);
            api.Call(new XElement("c",new XAttribute("op","send"),new XAttribute("peer",other),new XAttribute("body","missing-source"),new XElement("path",missing)));
            var lost=Wait(()=>Message(peer.Call(Command("state")),"missing-source","in"));File.Delete(missing);
            peer.Call(new XElement("c",new XAttribute("op","receive"),new XAttribute("id",(string)lost.Attribute("id")),new XAttribute("path",failedDest)));
            Wait(()=>{var n=Message(peer.Call(Command("state")),"missing-source","in");if((string)n.Attribute("transfer")=="complete")throw new Exception("Missing source reported complete");return (string)n.Attribute("transfer")=="error"?n:null;});
            if(Directory.GetFiles(failedDest).Length!=0)throw new Exception("Missing source created a fake file");
            Console.WriteLine("PASS missing source fails without false completion or a fake file");
            string locked=Path.Combine(root,"locked.bin"),lockedDest=Path.Combine(root,"locked-received");File.WriteAllText(locked,"source data");Directory.CreateDirectory(lockedDest);
            api.Call(new XElement("c",new XAttribute("op","send"),new XAttribute("peer",other),new XAttribute("body","locked-source"),new XElement("path",locked)));
            var lockedOffer=Wait(()=>Message(peer.Call(Command("state")),"locked-source","in"));
            using(var handle=File.Open(locked,FileMode.Open,FileAccess.ReadWrite,FileShare.None)) {
                peer.Call(new XElement("c",new XAttribute("op","receive"),new XAttribute("id",(string)lockedOffer.Attribute("id")),new XAttribute("path",lockedDest)));
                Wait(()=>{var n=Message(peer.Call(Command("state")),"locked-source","in");if((string)n.Attribute("transfer")=="complete")throw new Exception("Locked source reported complete");return (string)n.Attribute("transfer")=="error"?n:null;});
            }
            if(Directory.GetFiles(lockedDest).Length!=0 || (string)Message(api.Call(Command("state")),"locked-source","out").Attribute("transfer")=="complete")throw new Exception("Locked source created a fake successful transfer");
            Console.WriteLine("PASS locked source fails on both sides without a fake empty file");
            peer.Call(new XElement("c",new XAttribute("op","receive"),new XAttribute("id",(string)lockedOffer.Attribute("id")),new XAttribute("path",lockedDest)));
            Wait(()=>{var n=Message(peer.Call(Command("state")),"locked-source","in");return (string)n.Attribute("transfer")=="complete"?n:null;});
            Wait(()=>{var n=Message(api.Call(Command("state")),"locked-source","out");return (string)n.Attribute("transfer")=="complete"?n:null;});
            if(File.ReadAllText(Path.Combine(lockedDest,"locked.bin"))!="source data")throw new Exception("Retry bytes incorrect");
            Console.WriteLine("PASS retry after source unlock saves correct bytes and clears the sender failure");
            // Stop the sender after the offer. A real TCP refusal must identify connection failure.
            string offline=Path.Combine(root,"offline.bin"),offlineDest=Path.Combine(root,"offline-received");File.WriteAllText(offline,"source");Directory.CreateDirectory(offlineDest);
            peer.Call(new XElement("c",new XAttribute("op","send"),new XAttribute("peer",me),new XAttribute("body","offline-source"),new XElement("path",offline)));
            var stopped=Wait(()=>Message(api.Call(Command("state")),"offline-source","in"));peer.Call(Command("stop"));
            try { api.Call(new XElement("c",new XAttribute("op","receive"),new XAttribute("id",(string)stopped.Attribute("id")),new XAttribute("path",offlineDest))); } catch(Exception) { }
            var refused=Wait(()=>{var n=Message(api.Call(Command("state")),"offline-source","in");return (string)n.Attribute("transfer")=="error"?n:null;});
            if(!((string)refused.Attribute("transferError")??"").Contains("无法连接发送方"))throw new Exception("TCP refusal lost its diagnostic: "+refused);
            Console.WriteLine("PASS real TCP refusal reports an actionable connection error, not completion");
        }}finally{api.Call(Command("stop"));}
    }
}
