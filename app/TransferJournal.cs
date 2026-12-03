using System;
using System.Collections.Generic;
using System.Globalization;
using System.IO;
using System.Linq;
using System.Runtime.InteropServices;
using System.Security.AccessControl;
using System.Security.Cryptography;
using System.Security.Principal;
using System.Text;
using System.Text.RegularExpressions;
using System.Threading;
using System.Xml.Linq;
using Microsoft.Win32.SafeHandles;

namespace LanTrans {
    // Local schema1, only fixed metadata and unsigned numbers. Never pass a
    // snapshot/body/error message/path into this journal.
    internal sealed class TransferJournal {
        const int Limit=262144;
        readonly object sync=new object();
        readonly List<string> memory=new List<string>();
        readonly Queue<string> pending=new Queue<string>();
        readonly string root,session=Guid.NewGuid().ToString(),runtime;
        ulong sequence,nativeSequence,evicted,diskDropped,writeFailures;
        bool worker;
        string status="memory_only";
        static readonly HashSet<string> Numbers=new HashSet<string>(("sequence time_ms native_time_ms category direction offer packet command suite host_status advertised_status key_capa authenticated_ec selected_capa before after error done total dropped native_sequence operation result io_phase io_active_ms io_max_ms io_max_phase io_recv_idle_ms io_calls io_slow_calls io_wait_ms io_recv_ms io_open_ms io_write_ms io_flush_ms io_close_ms io_inflight io_recv_count io_first_recv_ms io_gap_max_ms io_gap_start_tick io_gap_end_tick io_gap_start_done io_gap_end_done io_gap_phase io_gap_phase_ms io_gap_mask io_gap_uncovered_ms io_metadata_ms io_process_ms io_result io_os_error io_error_count io_last_error_phase io_last_os_error").Split(' '));
        static readonly HashSet<string> Stages=new HashSet<string>(new[]{"session_start","native","action","local_failure"});
        public TransferJournal(string directory) {
            root=directory;
            try {using(var sha=SHA256.Create())using(var file=File.OpenRead(typeof(TransferJournal).Assembly.Location))runtime=String.Concat(sha.ComputeHash(file).Select(b=>b.ToString("x2")));}
            catch {runtime="unavailable";}
            Record("session_start",new Dictionary<string,ulong>());
        }
        static void Increment(ref ulong value){if(value<UInt64.MaxValue)value++;}
        public void Record(string stage,Dictionary<string,ulong> fields) {
            try {
                if(!Stages.Contains(stage)||fields.Keys.Any(k=>!Numbers.Contains(k)))return;
                lock(sync) {
                    Increment(ref sequence);
                    var row=new SortedDictionary<string,string>();
                    foreach(var field in fields)row[field.Key]=field.Value.ToString(CultureInfo.InvariantCulture);
                    row["schema"]="1";row["side"]="windows";row["stage"]=stage;row["session"]=session;row["runtime_sha256"]=runtime;
                    row["sequence"]=sequence.ToString(CultureInfo.InvariantCulture);
                    row["time_ms"]=((ulong)(DateTime.UtcNow-new DateTime(1970,1,1)).TotalMilliseconds).ToString(CultureInfo.InvariantCulture);
                    string line="{"+String.Join(",",row.Select(p=>"\""+p.Key+"\":\""+p.Value+"\""))+"}";
                    if(memory.Count==128){memory.RemoveAt(0);Increment(ref evicted);}memory.Add(line);
                    if(root==null)return;
                    if(pending.Count==128){Increment(ref diskDropped);return;}pending.Enqueue(line);
                    if(!worker){worker=true;ThreadPool.QueueUserWorkItem(Drain);}
                }
            }catch{/* Diagnostic allocation/queue failures never fail a transfer. */}
        }
        public void Observe(XElement snapshot) {
            try {var container=snapshot.Element("transferDiagnostics");if(container==null)return;
                foreach(var trace in container.Elements("trace")) {
                    ulong number,category;
                    if(!UInt64.TryParse((string)trace.Attribute("sequence"),out number)||number<=nativeSequence||
                        !UInt64.TryParse((string)trace.Attribute("category"),out category)||category<1||category>26)continue;
                    var fields=new Dictionary<string,ulong>();
                    foreach(var attr in trace.Attributes()) {
                        string name=attr.Name.LocalName=="elapsed"?"native_time_ms":attr.Name.LocalName=="sequence"?"native_sequence":attr.Name.LocalName;
                        ulong value;if(Numbers.Contains(name)&&UInt64.TryParse(attr.Value,out value))fields[name]=value;
                    }
                    ulong lost;if(UInt64.TryParse((string)container.Attribute("dropped"),out lost))fields["dropped"]=lost;
                    Record("native",fields);nativeSequence=number;
                }
            }catch{}
        }
        void Drain(object ignored) {
            while(true){string line;lock(sync){if(pending.Count==0){worker=false;return;}line=pending.Dequeue();}
                try {Write(line);lock(sync)status="ok";}
                catch {lock(sync){Increment(ref writeFailures);status="write_failed";}}
            }
        }
        static bool Reparse(string path){return (File.GetAttributes(path)&FileAttributes.ReparsePoint)!=0;}
        void EnsureDirectory() {
            if(Directory.Exists(root)){if(Reparse(root))throw new IOException();return;}
            var security=new DirectorySecurity();security.SetAccessRuleProtection(true,false);
            security.AddAccessRule(new FileSystemAccessRule(WindowsIdentity.GetCurrent().User,FileSystemRights.FullControl,InheritanceFlags.ContainerInherit|InheritanceFlags.ObjectInherit,PropagationFlags.None,AccessControlType.Allow));
            security.AddAccessRule(new FileSystemAccessRule(new SecurityIdentifier(WellKnownSidType.LocalSystemSid,null),FileSystemRights.FullControl,InheritanceFlags.ContainerInherit|InheritanceFlags.ObjectInherit,PropagationFlags.None,AccessControlType.Allow));
            Directory.CreateDirectory(root,security);if(Reparse(root))throw new IOException();
        }
        [StructLayout(LayoutKind.Sequential)] struct FileInfoNative {public uint Attributes;public System.Runtime.InteropServices.ComTypes.FILETIME Created,Accessed,Written;public uint Volume,SizeHigh,SizeLow,Links,IndexHigh,IndexLow;}
        [DllImport("kernel32.dll",CharSet=CharSet.Unicode,SetLastError=true)] static extern SafeFileHandle CreateFile(string path,uint access,uint share,IntPtr security,uint creation,uint flags,IntPtr template);
        [DllImport("kernel32.dll",SetLastError=true)] static extern bool GetFileInformationByHandle(SafeFileHandle handle,out FileInfoNative info);
        static FileStream OpenLog(string path,bool write) {
            var handle=CreateFile(path,write?0x40000000u:0x80000000u,7,IntPtr.Zero,write?4u:3u,0x00200080,IntPtr.Zero);
            FileInfoNative info;
            if(handle.IsInvalid||!GetFileInformationByHandle(handle,out info)||(info.Attributes&0x410)!=0){handle.Dispose();throw new IOException();}
            try{return new FileStream(handle,write?FileAccess.Write:FileAccess.Read);}catch{handle.Dispose();throw;}
        }
        void Write(string line) {
            EnsureDirectory();string path=Path.Combine(root,"file-transfer.jsonl"),old=Path.Combine(root,"file-transfer.previous.jsonl");
            byte[] bytes=Encoding.UTF8.GetBytes(line+"\n");if(bytes.Length>4096)throw new IOException();
            bool rotate;using(var file=OpenLog(path,true))rotate=file.Length+bytes.Length>Limit;
            if(rotate){if(File.Exists(old)){if(Reparse(old))throw new IOException();File.Delete(old);}if(Reparse(path))throw new IOException();File.Move(path,old);}
            using(var file=OpenLog(path,true)){file.Seek(0,SeekOrigin.End);file.Write(bytes,0,bytes.Length);}
        }
        static bool ValidLine(string line) {
            if(line.Length>4096||!line.StartsWith("{")||!line.EndsWith("}"))return false;
            var matches=Regex.Matches(line,"\"([a-z_][a-z0-9_]*)\":\"([a-zA-Z0-9_-]+)\"");var row=new Dictionary<string,string>();int at=1;
            foreach(Match m in matches){if(m.Index!=at||row.ContainsKey(m.Groups[1].Value))return false;row[m.Groups[1].Value]=m.Groups[2].Value;at=m.Index+m.Length;if(at<line.Length-1){if(line[at]!=',')return false;at++;}}
            string value;Guid id;
            if(at!=line.Length-1||!row.TryGetValue("schema",out value)||value!="1"||!row.TryGetValue("side",out value)||value!="windows"||
                !row.TryGetValue("stage",out value)||!Stages.Contains(value)||!row.TryGetValue("session",out value)||!Guid.TryParse(value,out id)||
                !row.TryGetValue("runtime_sha256",out value)||(value!="unavailable"&&!Regex.IsMatch(value,"^[0-9a-f]{64}$")))return false;
            foreach(var p in row){if(new[]{"schema","side","stage","session","runtime_sha256"}.Contains(p.Key))continue;ulong n;if(!Numbers.Contains(p.Key)||!UInt64.TryParse(p.Value,out n))return false;}
            return row.ContainsKey("sequence")&&row.ContainsKey("time_ms");
        }
        public string Report() {
            var lines=new List<string>();
            if(root!=null)foreach(string name in new[]{"file-transfer.previous.jsonl","file-transfer.jsonl"}) {
                try {if(Reparse(root))continue;using(var file=OpenLog(Path.Combine(root,name),false)){
                    if(file.Length>Limit+4096)continue;using(var reader=new StreamReader(file,Encoding.UTF8)){
                        string line;while((line=reader.ReadLine())!=null){if(ValidLine(line)){lines.Add(line);if(lines.Count>128)lines.RemoveAt(0);}}
                    }
                }}catch{}
            }
            lock(sync){foreach(var line in memory)if(!lines.Contains(line))lines.Add(line);
                return "LanTrans transfer diagnostics schema1; side=windows\n日志状态="+status+"，memory_evicted="+evicted+"，disk_dropped="+diskDropped+"，write_failures="+writeFailures+
                    "\ncategory 1=offer,2=cache,3=authenticated EC,4=prepared,5=selected,6=request built,7=connecting,8=connected,9=request sent,10=body,11=complete,12=cancel,13=EOF,14=socket,15=disk,16=timeout,17=negotiation rejected,18=unsigned key reply,19=key reply rejected,20=cache update,21=source changed,22=sending,23=stopped,24=key query.\n方向0接收/1发送/2未知；native_time_ms为本端单调时钟，不用于跨机对时。offer/packet用于双端关联。阶段仅为观察点，非唯一归责。\n"+String.Join("\n",lines.Skip(Math.Max(0,lines.Count-128)));
            }
        }
        // Tests may wait for their own isolated journal; production never waits.
        internal bool Idle {get{lock(sync)return !worker;}}
        internal void Flush(){for(int i=0;!Idle&&i<100;i++)Thread.Sleep(10);}
    }
}
