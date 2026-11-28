using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Security.Cryptography;
using System.Text.RegularExpressions;
using System.Threading.Tasks;
using System.Xml;
using System.Xml.Linq;

namespace LanTrans {
    internal sealed class PrintTaskRecord {
        internal string Id, Direction, Peer, Packet, MessageId, Quality, Hash, State, Detail = "", Path = "", Profile = "", Printer = "", RepairId = "", RepairPath = "";
        internal int JobId, Ahead = -1, Revision;
        internal bool AutoRotate;
        internal int WireVersion = 2;
        internal long Order;
        internal DateTime LastSent, LastHeard, RepairStarted;
        internal XElement Xml() {
            return new XElement("task", new XAttribute("id", Id), new XAttribute("direction", Direction), new XAttribute("peer", Peer), new XAttribute("packet", Packet),
                new XAttribute("message", MessageId ?? ""), new XAttribute("quality", Quality), new XAttribute("hash", Hash), new XAttribute("state", State), new XAttribute("detail", Detail),
                new XAttribute("path", Path), new XAttribute("profile", Profile), new XAttribute("printer", Printer), new XAttribute("repair", RepairId), new XAttribute("repairPath", RepairPath),
                new XAttribute("job", JobId), new XAttribute("ahead", Ahead), new XAttribute("revision", Revision), new XAttribute("order", Order), new XAttribute("rotate",AutoRotate),new XAttribute("wireVersion",WireVersion));
        }
        internal static PrintTaskRecord Parse(XElement n) {
            return new PrintTaskRecord { Id=(string)n.Attribute("id"), Direction=(string)n.Attribute("direction"), Peer=(string)n.Attribute("peer"), Packet=(string)n.Attribute("packet"), MessageId=(string)n.Attribute("message"),
                Quality=(string)n.Attribute("quality"), Hash=(string)n.Attribute("hash"), State=(string)n.Attribute("state"), Detail=(string)n.Attribute("detail")??"", Path=(string)n.Attribute("path")??"", Profile=(string)n.Attribute("profile")??"", Printer=(string)n.Attribute("printer")??"",
                RepairId=(string)n.Attribute("repair")??"", RepairPath=(string)n.Attribute("repairPath")??"", JobId=(int?)n.Attribute("job")??0, Ahead=(int?)n.Attribute("ahead")??-1, Revision=(int?)n.Attribute("revision")??0, Order=(long?)n.Attribute("order")??0, AutoRotate=(bool?)n.Attribute("rotate")??false, WireVersion=(int?)n.Attribute("wireVersion")??1 };
        }
    }
    internal sealed class RemotePrintService {
        internal readonly string Root;
        private readonly IPrintBackend backend;
        private readonly ImageStore images;
        private readonly Func<string,string,XElement> findImage;
        private readonly Action<string,string,string> repaired;
        private readonly Func<string,XElement,string,Task> send;
        private readonly Dictionary<string,PrintTaskRecord> tasks = new Dictionary<string,PrintTaskRecord>();
        private readonly HashSet<string> seen = new HashSet<string>();
        private readonly Queue<string> seenOrder = new Queue<string>();
        private readonly HashSet<string> preparing = new HashSet<string>();
        private readonly object sync = new object();
        private Task submission;
        private DateTime nextQueue;
        private long order;
        internal bool Enabled;
        internal bool AllowSubmission = true;
        internal Action<PrintTaskRecord> Missing;
        internal Action Changed;
        internal bool IsSubmitting { get { return submission != null && !submission.IsCompleted; } }
        internal bool IsReceiving { get { return Records.Any(j=>j.Direction=="in"&&j.State=="receiving"); } }
        internal string BindingPath(string quality) { Quality(quality); return System.IO.Path.Combine(Root, quality + ".xml"); }
        internal static void Quality(string value) { if(value!="high" && value!="standard") throw new IOException("打印质量无效。"); }
        internal static string HashFile(string path) { using(var stream=File.OpenRead(path)) using(var sha=SHA256.Create()) return BitConverter.ToString(sha.ComputeHash(stream)).Replace("-", "").ToLowerInvariant(); }
        internal static bool Terminal(string state) { return new[]{"completed","sent_to_printer","left_queue","cancelled","error","unknown"}.Contains(state); }
        private static bool Token(string value) { return value!=null && Regex.IsMatch(value,"^[a-f0-9]{32}$"); }
        private static bool Digest(string value) { return value!=null && Regex.IsMatch(value,"^[a-f0-9]{64}$"); }
        private string Key(string direction,string id) { return direction+":"+id; }
        internal RemotePrintService(string root,ImageStore images,IPrintBackend backend,Func<string,string,XElement> findImage,Action<string,string,string> repaired,Func<string,XElement,string,Task> send) {
            Root=System.IO.Path.GetFullPath(root); this.images=images; this.backend=backend; this.findImage=findImage; this.repaired=repaired; this.send=send;
            string file=System.IO.Path.Combine(Root,"tasks.xml");
            if(File.Exists(file)) {
                using(var reader=XmlReader.Create(file,new XmlReaderSettings { DtdProcessing=DtdProcessing.Prohibit,XmlResolver=null,MaxCharactersInDocument=16*1024*1024 })) {
                    var source=XElement.Load(reader);
                    foreach(var n in source.Elements("task")) {
                        var job=PrintTaskRecord.Parse(n);
                        if(!Token(job.Id)||!Contact.IsDeviceId(job.Peer)||!Digest(job.Hash)||(job.Direction!="in"&&job.Direction!="out")) throw new IOException("打印任务日志损坏，已停止自动打印以避免重复出纸。");
                        tasks.Add(Key(job.Direction,job.Id),job); order=Math.Max(order,job.Order);
                        if(job.Direction=="in" && job.State=="new") { job.State="error"; job.Detail="准备任务时程序中断，请重新发起打印"; job.Revision++; }
                        if(job.Direction=="in" && new[]{"submitting","spooling"}.Contains(job.State)) { job.State=job.JobId>0?"queued":"unknown"; job.Detail=job.JobId>0?"正在核对 Windows 队列":"上次提交被中断，结果待核对，请勿自动重印"; job.Revision++; }
                        if(job.Direction=="in" && job.State=="receiving") { job.State="file_missing"; job.Detail="补传中断，请重新补传"; job.RepairId=""; job.Revision++; }
                    }
                }
            }
        }
        private void Save() {
            lock(sync) {
                Directory.CreateDirectory(Root); string path=System.IO.Path.Combine(Root,"tasks.xml"), temp=path+".tmp";
                var xml=new XElement("print-tasks",new XAttribute("version",1),tasks.Values.Select(j=>j.Xml()));
                using(var stream=new FileStream(temp,FileMode.Create,FileAccess.Write,FileShare.None)) { xml.Save(stream); stream.Flush(true); }
                if(File.Exists(path)) File.Replace(temp,path,null); else File.Move(temp,path);
            }
        }
        private void State(PrintTaskRecord job,string state,string detail="",int ahead=-1) {
            lock(sync) { if(job.State==state && job.Detail==detail && job.Ahead==ahead) return; job.State=state; job.Detail=detail; job.Ahead=ahead; if(job.Direction=="in") job.Revision++; Save(); }
            if(Changed!=null) Changed();
        }
        internal PrintTaskRecord Latest(string message) { lock(sync) return tasks.Values.Where(j=>j.MessageId==message).OrderByDescending(j=>j.Order).FirstOrDefault(); }
        internal List<PrintTaskRecord> Records { get { lock(sync) return tasks.Values.ToList(); } }
        internal static string Caption(PrintTaskRecord job) {
            string quality=job.Quality=="high"?"高质量":"标准", state;
            switch(job.State) {
                case "requesting": state="正在请求打印"; break;
                case "file_missing": state=job.Direction=="out"?"对方文件已丢失，等待确认补传":"原图已丢失，等待发送方补传"; break;
                case "repair_sending": state="正在补传原图"; break;
                case "receiving": state="正在接收补传图片"; break;
                case "pending": case "queued": state=job.Ahead>=0?"排队中，前方还有 "+job.Ahead+" 个任务":"排队中，正在读取队列"; break;
                case "submitting": case "spooling": state="正在加入 Windows 打印队列"; break;
                case "printing": state="正在打印"; break;
                case "blocked": state="队列暂停或打印机需要处理"; break;
                case "paused": state="接收方暂停了打印服务"; break;
                case "completed": state="Windows 报告打印完成"; break;
                case "sent_to_printer": state="已发送至打印机"; break;
                case "left_queue": state="已离开 Windows 队列，出纸结果请核对"; break;
                case "unknown": state="提交结果待核对，未自动重印"; break;
                case "cancelled": state="打印任务已取消"; break;
                default: state="打印失败"; break;
            }
            return quality+"打印 · "+state+(String.IsNullOrEmpty(job.Detail)?"":"\n"+job.Detail);
        }
        internal static string Packet(string message) {
            var match=Regex.Match(message??"","^s-([0-9]+)-device-[a-f0-9]{64}$"); if(!match.Success) throw new IOException("原图片消息标识无效。"); return match.Groups[1].Value;
        }
        private XElement Wire(PrintTaskRecord job,string kind) {
            var xml=new XElement("lan-print",new XAttribute("v",job.WireVersion),new XAttribute("kind",kind),new XAttribute("id",job.Id),new XAttribute("packet",job.Packet),new XAttribute("quality",job.Quality),new XAttribute("hash",job.Hash));
            if(job.WireVersion==2) xml.Add(new XAttribute("rotate",job.AutoRotate?"1":"0")); return xml;
        }
        private async Task Status(PrintTaskRecord job) {
            var xml=Wire(job,"status"); lock(sync) { xml.Add(new XAttribute("state",job.State),new XAttribute("revision",job.Revision),new XAttribute("ahead",job.Ahead),new XAttribute("job",job.JobId),new XAttribute("detail",job.Detail.Length>300?job.Detail.Substring(0,300):job.Detail),new XAttribute("printer",job.Printer)); }
            await send(job.Peer,xml,""); job.LastSent=DateTime.UtcNow;
        }
        internal async Task Request(string peer,string message,string quality,string path,bool autoRotate = false) {
            lock(sync) { if(!preparing.Add(message)) throw new IOException("这个图片打印请求正在准备，请稍候。"); }
            try {
            Quality(quality); if(!Contact.IsDeviceId(peer)||!images.Owns(path)||!File.Exists(path)) throw new IOException("本机原图已丢失，无法请求打印。");
            var previous=Latest(message); if(previous!=null && !Terminal(previous.State)) throw new IOException("这张图片已有未结束的打印任务。");
            string hash=await Task.Run(()=>HashFile(path));
            var job=new PrintTaskRecord { Id=Guid.NewGuid().ToString("N"),Direction="out",Peer=peer,Packet=Packet(message),MessageId=message,Quality=quality,Hash=hash,State="requesting",Path=path,Order=++order,AutoRotate=autoRotate };
            lock(sync) { tasks.Add(Key("out",job.Id),job); Save(); }
            await send(peer,Wire(job,"request"),""); job.LastSent=DateTime.UtcNow; if(Changed!=null) Changed();
            } finally { lock(sync) preparing.Remove(message); }
        }
        internal async Task Repair(PrintTaskRecord job) {
            if(job.Direction!="out"||job.State!="file_missing") return;
            if(!images.Owns(job.Path)||!File.Exists(job.Path)||await Task.Run(()=>HashFile(job.Path))!=job.Hash) throw new IOException("本机原图也已丢失或被修改，不能补传原图片。");
            State(job,"repair_sending");
            try { await send(job.Peer,Wire(job,"repair"),job.Path); job.LastSent=DateTime.UtcNow; }
            catch { State(job,"file_missing","补传未发送成功，请重试"); throw; }
        }
        private bool Same(PrintTaskRecord job,string peer,XElement xml) { return job.Peer==peer && job.Packet==(string)xml.Attribute("packet")&&job.Quality==(string)xml.Attribute("quality")&&job.Hash==(string)xml.Attribute("hash") && job.AutoRotate==((string)xml.Attribute("rotate")=="1"); }
        private XElement ParseControl(XElement message) {
            if((string)message.Attribute("encrypted")!="1" || (string)message.Attribute("signed")!="1") return null;
            string body=(string)message.Element("body")??""; if(body.Length>8192) return null;
            try {
                using(var reader=XmlReader.Create(new StringReader(body),new XmlReaderSettings { DtdProcessing=DtdProcessing.Prohibit,XmlResolver=null,MaxCharactersInDocument=8192 })) {
                    var n=XElement.Load(reader);
                    if(n.Name!="lan-print"||!new[]{"1","2"}.Contains((string)n.Attribute("v"))||((string)n.Attribute("v")=="2"&&!new[]{"0","1"}.Contains((string)n.Attribute("rotate")))||!Token((string)n.Attribute("id"))||!Digest((string)n.Attribute("hash"))||!Regex.IsMatch((string)n.Attribute("packet")??"","^[0-9]{1,10}$")) return null;
                    Quality((string)n.Attribute("quality")); return n;
                }
            } catch { return null; }
        }
        private async Task ReceiveRequest(string peer,XElement xml) {
            string id=(string)xml.Attribute("id"); PrintTaskRecord job;
            if(tasks.TryGetValue(Key("in",id),out job)) { if(Same(job,peer,xml)) { job.LastHeard=DateTime.UtcNow; await Status(job); } return; }
            job=new PrintTaskRecord { Id=id,Direction="in",Peer=peer,Packet=(string)xml.Attribute("packet"),Quality=(string)xml.Attribute("quality"),Hash=(string)xml.Attribute("hash"),State="new",Order=++order,LastHeard=DateTime.UtcNow };
            job.AutoRotate=(string)xml.Attribute("rotate")=="1";
            job.WireVersion=(int)xml.Attribute("v");
            job.MessageId="r-"+peer+"-"+job.Packet;
            lock(sync) { tasks.Add(Key("in",id),job); Save(); }
            if(!Enabled) State(job,"error","接收方未开启图片打印服务");
            else {
                try {
                    var profile=PhotoPrintProfile.Load(BindingPath(job.Quality));
                    string copy=System.IO.Path.Combine(Root,"profiles",job.Id+".xml"); profile.Save(copy); job.Profile=copy; job.Printer=profile.Printer;
                    var image=findImage(peer,job.Packet); string path=image==null?"":(string)image.Attribute("imagePath")??"";
                    if(images.Owns(path)&&File.Exists(path)&&await Task.Run(()=>HashFile(path))==job.Hash) { job.Path=path; State(job,"pending"); }
                    else State(job,"file_missing","接收方的原图不存在或缓存已被清理");
                } catch(Exception error) { State(job,"error",error.Message); }
            }
            await Status(job);
        }
        private void ReceiveStatus(string peer,XElement xml) {
            PrintTaskRecord job; if(!tasks.TryGetValue(Key("out",(string)xml.Attribute("id")),out job)||!Same(job,peer,xml)) return;
            int revision; if(!Int32.TryParse((string)xml.Attribute("revision"),out revision)||revision<job.Revision) return;
            job.LastHeard=DateTime.UtcNow; if(revision==job.Revision) return;
            string state=(string)xml.Attribute("state");
            if(!new[]{"file_missing","receiving","pending","queued","submitting","spooling","printing","blocked","paused","completed","sent_to_printer","left_queue","cancelled","error","unknown"}.Contains(state)) return;
            job.Revision=revision; job.State=state; job.Detail=(string)xml.Attribute("detail")??""; job.Printer=(string)xml.Attribute("printer")??""; job.JobId=(int?)xml.Attribute("job")??0; job.Ahead=(int?)xml.Attribute("ahead")??-1; Save();
            if(Changed!=null) Changed(); if(state=="file_missing"&&Missing!=null) Missing(job);
        }
        private async Task ReceiveRepair(string peer,XElement xml,XElement native) {
            PrintTaskRecord job;
            if(!tasks.TryGetValue(Key("in",(string)xml.Attribute("id")),out job)||!Same(job,peer,xml)||job.State!="file_missing") return;
            string name=(string)native.Element("files")??""; long size=(long?)native.Attribute("imageSize")??0;
            if(name!=System.IO.Path.GetFileName(name)||name.IndexOfAny(System.IO.Path.GetInvalidFileNameChars())>=0||!ImageStore.Supports(name)) return;
            images.CheckBudget(size); string directory=images.NewDirectory("repair-"+job.Id);
            job.RepairId=(string)native.Attribute("id"); job.RepairPath=System.IO.Path.Combine(directory,name); job.RepairStarted=DateTime.UtcNow;
            State(job,"receiving"); await receive(job.RepairId,directory); await Status(job);
        }
        internal Func<string,string,Task> receive;
        internal async Task Tick(XElement snapshot) {
            foreach(var native in snapshot.Element("messages").Elements("message").Where(n=>(string)n.Attribute("direction")=="in"&&new[]{"control","repair"}.Contains((string)n.Attribute("kind"))).ToList()) {
                string id=(string)native.Attribute("id"); if(seen.Contains(id)) continue;
                var xml=ParseControl(native); seen.Add(id); seenOrder.Enqueue(id); if(seenOrder.Count>8192) seen.Remove(seenOrder.Dequeue()); if(xml==null) continue;
                string peer=(string)native.Attribute("peer"); if(!Contact.IsDeviceId(peer)) continue;
                try {
                    switch((string)xml.Attribute("kind")) {
                        case "request": await ReceiveRequest(peer,xml); break;
                        case "status": ReceiveStatus(peer,xml); break;
                        case "repair": await ReceiveRepair(peer,xml,native); break;
                    }
                } catch(Exception error) { PrintTaskRecord task; if(tasks.TryGetValue(Key("in",(string)xml.Attribute("id")),out task)&&task.Peer==peer) State(task,"error",error.Message); }
            }
            foreach(var job in Records.Where(j=>j.Direction=="in"&&j.State=="receiving")) {
                var native=snapshot.Element("messages").Elements("message").FirstOrDefault(n=>(string)n.Attribute("id")==job.RepairId);
                string transfer=native==null?"unavailable":(string)native.Attribute("transfer");
                if(transfer=="complete") {
                    try {
                        if(!images.Owns(job.RepairPath)||!File.Exists(job.RepairPath)||await Task.Run(()=>HashFile(job.RepairPath))!=job.Hash) throw new IOException("补传图片校验失败");
                        await Task.Run(()=>{using(var bitmap=NativePhotoPrinter.LoadOriginal(job.RepairPath)) { }});
                        job.Path=job.RepairPath; repaired(job.Peer,job.Packet,job.Path); State(job,"pending");
                    } catch(Exception error) { State(job,"file_missing",error.Message); }
                } else if(transfer=="error"||transfer=="unavailable"||DateTime.UtcNow-job.RepairStarted>TimeSpan.FromMinutes(2)) State(job,"file_missing","补传未完成，可重新发送原图");
            }
            if(submission!=null && submission.IsCompleted) { await submission; submission=null; }
            if(DateTime.UtcNow>=nextQueue) {
                nextQueue=DateTime.UtcNow.AddSeconds(2);
                await RefreshQueues();
                foreach(var job in Records) {
                    try {
                        if(job.Direction=="out"&&!Terminal(job.State)&&DateTime.UtcNow-job.LastSent>TimeSpan.FromSeconds(5)) { await send(job.Peer,Wire(job,"request"),""); job.LastSent=DateTime.UtcNow; }
                        if(job.Direction=="in"&&DateTime.UtcNow-job.LastSent>TimeSpan.FromSeconds(2) && (!Terminal(job.State)||DateTime.UtcNow-job.LastHeard<TimeSpan.FromMinutes(1))) await Status(job);
                    } catch { }
                }
            }
            if(!IsSubmitting && AllowSubmission && !NativePhotoPrinter.IsBusy) {
                var next=Records.Where(j=>j.Direction=="in"&&j.State=="pending").OrderBy(j=>j.Order).FirstOrDefault();
                if(next!=null && Enabled) StartSubmission(next);
            }
        }
        private void StartSubmission(PrintTaskRecord job) {
            // Persist intent before calling Windows. An interrupted intent is never auto-reprinted.
            State(job,"submitting");
            submission=Task.Run(()=>{
                try {
                    if(!images.Owns(job.Path)||!File.Exists(job.Path)||HashFile(job.Path)!=job.Hash) { State(job,"file_missing","原图在提交前已丢失"); return; }
                    var profile=PhotoPrintProfile.Load(job.Profile);
                    var result=backend.Submit(job.Path,profile,job.AutoRotate,id=>{lock(sync) {job.JobId=id; State(job,"spooling");}});
                    job.JobId=result.JobId; State(job,"queued");
                } catch(Exception error) { State(job,job.JobId>0?"unknown":"error",error.Message); }
            });
        }
        private async Task RefreshQueues() {
            var incoming=Records.Where(j=>j.Direction=="in"&&!Terminal(j.State)&&j.Printer.Length>0).ToList();
            foreach(string printer in incoming.Select(j=>j.Printer).Distinct()) {
                List<PrinterJob> queue;
                try { queue=await Task.Run(()=>backend.Queue(printer)); }
                catch(Exception error) { foreach(var job in incoming.Where(j=>j.Printer==printer&&j.JobId>0&&j.State!="spooling")) State(job,"blocked","无法读取 Windows 队列："+error.Message); continue; }
                foreach(var job in incoming.Where(j=>j.Printer==printer)) {
                    if(job.JobId>0 && job.State!="submitting" && job.State!="spooling") {
                        int index=queue.FindIndex(j=>j.Id==job.JobId);
                        if(index<0) State(job,queue.Count>=4096?"queued":"left_queue",queue.Count>=4096?"队列过长，位置暂不可读":"");
                        else {
                            var current=queue[index]; uint flags=current.Flags;
                            string state=(flags&0x104)!=0?"cancelled":(flags&0x80)!=0?"completed":(flags&0x1000)!=0?"sent_to_printer":(flags&0x663)!=0?"blocked":(flags&0x10)!=0?"printing":"queued";
                            int ahead=current.Position>0&&queue.All(j=>j.Position>0)?queue.Count(j=>j.Position<current.Position):index;
                            State(job,state,current.Detail,ahead);
                        }
                    } else if(job.State=="pending"||job.State=="paused") {
                        if(!Enabled) State(job,"paused","接收方已关闭我可打印");
                        else State(job,"pending","",queue.Count+incoming.Count(j=>j.Printer==printer&&j.Order<job.Order&&j.JobId==0&&new[]{"pending","submitting"}.Contains(j.State)));
                    }
                }
            }
        }
    }
}
