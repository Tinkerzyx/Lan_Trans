using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading;
using System.Threading.Tasks;
using System.Xml.Linq;
using LanTrans;

internal static class PrintJobsTests {
    private static void Check(bool value,string text) { if(!value) throw new Exception(text); }
    private sealed class FakePrinter : IPrintBackend {
        internal int Submits;
        internal readonly List<PrinterJob> Jobs=new List<PrinterJob>();
        internal readonly List<string> Qualities=new List<string>();
        internal readonly List<bool> Rotations=new List<bool>();
        internal bool FailAfterStart;
        public NativePhotoPrinter.PrintResult Submit(string path,PhotoPrintProfile profile,bool autoRotate,Action<int> started) {
            lock(Jobs) {
                Submits++; int id=100+Submits; Jobs.Add(new PrinterJob {Id=id,Position=Jobs.Count+1}); Qualities.Add(profile.Name); Rotations.Add(autoRotate); started(id);
                if(FailAfterStart) throw new IOException("simulated interruption after Windows accepted job");
                return new NativePhotoPrinter.PrintResult {JobId=id,Printer=profile.Printer};
            }
        }
        public List<PrinterJob> Queue(string printer) { lock(Jobs) return Jobs.Select(j=>new PrinterJob {Id=j.Id,Position=j.Position,Flags=j.Flags,Detail=j.Detail??""}).ToList(); }
        internal void Remove(int id) { lock(Jobs) { Jobs.RemoveAll(j=>j.Id==id); for(int i=0;i<Jobs.Count;i++) Jobs[i].Position=i+1; } }
    }
    private sealed class Endpoint {
        internal readonly string Id,Root;
        internal readonly ImageStore Images;
        internal readonly FakePrinter Backend=new FakePrinter();
        internal readonly List<XElement> Native=new List<XElement>();
        internal readonly Dictionary<string,XElement> History=new Dictionary<string,XElement>();
        internal RemotePrintService Service;
        internal Endpoint Other;
        internal int Controls, Repairs, Missing;
        internal Endpoint(string id,string root) {Id=id;Root=root;Images=new ImageStore(Path.Combine(root,"images"));}
        internal void Start() {
            Service=new RemotePrintService(Path.Combine(Root,"service"),Images,Backend,
                (peer,packet)=>{XElement n;return History.TryGetValue(packet,out n)?n:null;},
                (peer,packet,path)=>{XElement n;if(History.TryGetValue(packet,out n)) {n.SetAttributeValue("imagePath",path);n.SetAttributeValue("imageState","ready");}},
                (peer,xml,path)=>{
                    Check(peer==Other.Id,"wrong destination"); Controls++;
                    var n=new XElement("message",new XAttribute("id","control-"+Id+Controls),new XAttribute("direction","in"),new XAttribute("kind",path.Length==0?"control":"repair"),new XAttribute("peer",Id),new XAttribute("encrypted",1),new XAttribute("signed",1),new XAttribute("transfer",path.Length==0?"":"offered"),new XElement("body",xml.ToString(SaveOptions.DisableFormatting)),new XElement("files",path.Length==0?"":Path.GetFileName(path)));
                    if(path.Length>0) {Repairs++;n.SetAttributeValue("imageSize",new FileInfo(path).Length);n.SetAttributeValue("fixtureSource",path);} Other.Native.Add(n);return Task.FromResult(0);
                });
            Service.Enabled=true;
            Service.Missing=j=>Missing++;
            Service.receive=(id,dir)=>{var n=Native.Single(m=>(string)m.Attribute("id")==id);File.Copy((string)n.Attribute("fixtureSource"),Path.Combine(dir,(string)n.Element("files")));n.SetAttributeValue("transfer","complete");return Task.FromResult(0);};
        }
        internal XElement Snapshot() {return new XElement("state",new XElement("messages",Native.Select(n=>new XElement(n))));}
        internal void Bind(string tier) {
            byte[] bytes=new byte[220];BitConverter.GetBytes((ushort)220).CopyTo(bytes,68);BitConverter.GetBytes((uint)0x103).CopyTo(bytes,72);bytes[76]=1;bytes[78]=9;bytes[86]=1;
            new PhotoPrintProfile {Printer="Fixture printer",Driver="Fixture driver",DriverVersion="1",Machine=PhotoPrintProfile.MachineKey(),Name=tier,Mode=bytes}.Save(Service.BindingPath(tier));
        }
    }
    private static async Task Pump(Endpoint a,Endpoint b,bool queue=false) {
        for(int i=0;i<8;i++) {if(queue&&(i==4||i==6)) await Task.Delay(2150);await a.Service.Tick(a.Snapshot());await b.Service.Tick(b.Snapshot());await Task.Delay(20);}
    }
    private static async Task Run(string root) {
        var a=new Endpoint("device-"+new string('a',64),Path.Combine(root,"a")); var b=new Endpoint("device-"+new string('b',64),Path.Combine(root,"b"));a.Other=b;b.Other=a;a.Start();b.Start();b.Bind("high");b.Bind("standard");
        Directory.CreateDirectory(a.Images.Root);string source=Path.Combine(a.Images.Root,"source.png");
        File.WriteAllBytes(source,Convert.FromBase64String("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mP8/x8AAwMCAO+aL1kAAAAASUVORK5CYII="));
        Directory.CreateDirectory(b.Images.Root);string incoming=Path.Combine(b.Images.Root,"received.png");File.Copy(source,incoming);
        b.History["100"]=new XElement("message",new XAttribute("imagePath",incoming));
        b.Backend.Jobs.Add(new PrinterJob {Id=10,Position=1});b.Backend.Jobs.Add(new PrinterJob {Id=20,Position=2});
        string first="s-100-"+b.Id; await a.Service.Request(b.Id,first,"standard",source,false);await Pump(a,b,true);
        var firstJob=a.Service.Latest(first);Check(firstJob.State=="queued"&&firstJob.Ahead==2,"first job queue position must include two existing Windows jobs");Check(b.Backend.Submits==1,"one initial submit");
        b.Backend.Remove(10);await Pump(a,b,true);Check(firstJob.Ahead==1,"queue position must update after an earlier Windows job leaves");
        var replay=new XElement("lan-print",new XAttribute("v",1),new XAttribute("kind","request"),new XAttribute("id",firstJob.Id),new XAttribute("packet",100),new XAttribute("quality","standard"),new XAttribute("hash",firstJob.Hash));
        b.Native.Add(new XElement("message",new XAttribute("id","duplicate"),new XAttribute("peer",a.Id),new XAttribute("direction","in"),new XAttribute("kind","control"),new XAttribute("encrypted",1),new XAttribute("signed",1),new XElement("body",replay.ToString())));await Pump(a,b);Check(b.Backend.Submits==1,"replayed requests must not print twice");
        b.History["101"]=new XElement("message",new XAttribute("imagePath",Path.Combine(b.Images.Root,"missing.png")));
        string second="s-101-"+b.Id;await a.Service.Request(b.Id,second,"high",source,true);await Pump(a,b);
        var secondJob=a.Service.Latest(second);Check(secondJob.State=="file_missing"&&a.Missing==1,"missing original must be reported and prompt once");Check(b.Backend.Submits==1,"missing image must not print automatically");
        string taskId=secondJob.Id;await a.Service.Repair(secondJob);await Pump(a,b,true);
        Check(secondJob.Id==taskId&&b.Backend.Submits==2&&a.Repairs==1,"repair must continue the same task once");
        Check(File.ReadAllBytes((string)b.History["101"].Attribute("imagePath")).SequenceEqual(File.ReadAllBytes(source)),"repair original bytes and update original history entry");
        Check(b.History.Count==2&&b.Native.All(n=>(string)n.Attribute("kind")!="image"),"repair must not add a visible image message");Check(b.Backend.Qualities.SequenceEqual(new[]{"standard","high"}),"quality must select the receiver's matching preset");Check(b.Backend.Rotations.SequenceEqual(new[]{false,true}),"rotation choice must survive original-image repair");
        Check(secondJob.State=="queued"&&secondJob.Ahead==2,"repaired file joins the actual queue after the two existing jobs");
        b.Backend.Jobs.Single(j=>j.Id==firstJob.JobId).Flags=0x10;await Pump(a,b,true);Check(firstJob.State=="printing","Windows printing state must reach sender");
        b.Backend.Jobs.Single(j=>j.Id==firstJob.JobId).Flags=0x80;await Pump(a,b,true);Check(firstJob.State=="completed","Windows completion report must reach sender");
        b.Service.Enabled=false;b.History["102"]=new XElement("message",new XAttribute("imagePath",incoming));string third="s-102-"+b.Id;await a.Service.Request(b.Id,third,"standard",source);await Pump(a,b);Check(a.Service.Latest(third).State=="error"&&b.Backend.Submits==2,"disabled service must reject new print requests");
        b.Service.Enabled=true;b.Backend.FailAfterStart=true;b.History["103"]=new XElement("message",new XAttribute("imagePath",incoming));string fourth="s-103-"+b.Id;await a.Service.Request(b.Id,fourth,"standard",source);await Pump(a,b,true);
        Check(a.Service.Latest(fourth).State=="unknown","failure after Windows accepts job must require checking, not retry");int submitted=b.Backend.Submits;b.Start();await Pump(a,b,true);Check(b.Backend.Submits==submitted,"restart must not resubmit uncertain jobs");
        var invalid=new XElement("message",new XAttribute("id","unsigned"),new XAttribute("peer",a.Id),new XAttribute("direction","in"),new XAttribute("kind","control"),new XAttribute("encrypted",0),new XAttribute("signed",0),new XElement("body",replay.ToString()));b.Native.Add(invalid);await Pump(a,b);Check(b.Backend.Submits==submitted,"unsigned control cannot print");
        var log=XElement.Load(Path.Combine(b.Root,"service","tasks.xml"));var intent=new XElement(log.Elements("task").First());intent.SetAttributeValue("id",Guid.NewGuid().ToString("N"));intent.SetAttributeValue("state","submitting");intent.SetAttributeValue("job",0);log.Add(intent);log.Save(Path.Combine(b.Root,"service","tasks.xml"));b.Start();await Pump(a,b);Check(b.Service.Records.Any(j=>j.Id==(string)intent.Attribute("id")&&j.State=="unknown")&&b.Backend.Submits==submitted,"persisted unacknowledged submission intent must never be auto-reprinted");
        Console.WriteLine("PASS two-party print requests, standard/high binding, Windows queue position updates, lost-image confirmation, same-message repair, replay deduplication, service off, signed control checks and crash-safe no-reprint recovery; fake backend only");
    }
    [STAThread] private static int Main(string[] args) {try {Run(args[0]).GetAwaiter().GetResult();return 0;}catch(Exception error){Console.Error.WriteLine(error);return 1;}}
}
