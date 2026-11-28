using System;
using System.Diagnostics;
using System.IO;
using System.Reflection;
using System.Security.Cryptography;
using System.Text;
using System.Threading;
using System.Xml.Linq;
using LanTrans.Distribution;
using Microsoft.Win32;

internal static class DistributionTests {
    private static string Sign(string executable, string version, string key) {
        var release = new Release { Version = version, Url = Release.Origin + "/lan_trans/updates/releases/lan_LanTrans-" + version + ".exe", Hash = Release.Digest(executable), Length = new FileInfo(executable).Length };
        using (var rsa = new RSACryptoServiceProvider()) { rsa.PersistKeyInCsp = false; rsa.FromXmlString(key); release.Signature = Convert.ToBase64String(rsa.SignData(Encoding.UTF8.GetBytes(release.SigningText), CryptoConfig.MapNameToOID("SHA256"))); }
        return release.Xml().ToString();
    }
    private static void Refuse(Action action) { bool refused = false; try { action(); } catch { refused = true; } if (!refused) throw new InvalidOperationException("Unsafe update was accepted."); }
    private static void Assert(bool value, string message) { if (!value) throw new InvalidOperationException(message); }
    [STAThread]
    private static int Main(string[] args) {
        if(args.Length==3&&args[0]=="--fixture-apply") {
            string outcome=Path.Combine(Path.GetDirectoryName(args[2]),"fixture-result");
            try {Launcher.Apply(args[1],args[2]);Directory.CreateDirectory(Path.GetDirectoryName(outcome));File.WriteAllText(outcome,"ok");return 0;}
            catch(Exception e) {Directory.CreateDirectory(Path.GetDirectoryName(outcome));File.WriteAllText(outcome,e.ToString());return 1;}
        }
        try { return Run(args); } catch (Exception error) { Console.WriteLine(error.GetType().FullName); Console.WriteLine(error.Message); if (error.InnerException != null) { Console.WriteLine(error.InnerException.GetType().FullName); Console.WriteLine(error.InnerException.Message); } return 1; }
    }
    private static int Run(string[] args) {
        string directory = args[0]; string key = File.ReadAllText(Path.Combine(directory, "private.xml"));
        string old = Path.Combine(directory, "old.exe"), next = Path.Combine(directory, "next.exe");
        var parsed = Release.Parse(Sign(next, "0.1.9", key), Release.PublicKey()); parsed.VerifyFile(next);
        Assert(Release.VersionNumber("0.2.0") > Release.VersionNumber("0.1.9"), "Decimal carry comparison failed.");
        foreach (string value in new[] { "0.1.10", "0.01.9", "../0.1.9", "-1.0.0" }) Refuse(() => Release.VersionNumber(value));
        var manifest = parsed.Xml(); manifest.SetAttributeValue("version", "0.2.0"); Refuse(() => Release.Parse(manifest.ToString(), Release.PublicKey()));
        manifest = parsed.Xml(); manifest.SetAttributeValue("url", "http://evil.example/app.exe"); Refuse(() => Release.Parse(manifest.ToString(), Release.PublicKey()));
        manifest = parsed.Xml(); manifest.SetAttributeValue("sha256", new string('a', 64)); Refuse(() => Release.Parse(manifest.ToString(), Release.PublicKey()));
        Refuse(() => Release.ReadXml("<!DOCTYPE a [<!ENTITY secret SYSTEM 'file:///C:/Windows/win.ini'>]><a>&secret;</a>"));
        Refuse(() => Release.ReadXml(new string('x', 40000)));
        string corrupt = Path.Combine(directory, "corrupt.exe"); File.Copy(next, corrupt); using (var stream = new FileStream(corrupt, FileMode.Append)) stream.WriteByte(1); Refuse(() => parsed.VerifyFile(corrupt));
        Console.WriteLine("PASS signed manifest, tamper rejection, HTTPS origin/path restrictions, digest/length verification, XXE and size bounds");
        var held=new System.Net.Sockets.TcpListener(System.Net.IPAddress.Any,0);held.Start();int heldPort=((System.Net.IPEndPoint)held.LocalEndpoint).Port;
        try {
            Refuse(()=>UpdatePort.WaitUntilReleased(heldPort,TimeSpan.FromMilliseconds(150)));
            Assert(UpdatePort.IsListening(heldPort),"A genuine port owner must not be closed by the updater");
            var releasing=System.Threading.Tasks.Task.Run(()=>{Thread.Sleep(200);held.Stop();});
            UpdatePort.WaitUntilReleased(heldPort,TimeSpan.FromSeconds(3));releasing.Wait();
        } finally {held.Stop();}
        Console.WriteLine("PASS bounded same-port release waiting and genuine-owner preservation");
        string install = Path.Combine(directory, "installed"); Console.WriteLine("Installer extraction"); Installer.InstallFiles(install); Console.WriteLine("Installed payload verification"); Launcher.VerifyVersion(install, "0.1.8");
        string shortcut = Path.Combine(directory, "LanTrans.lnk"); Installer.Shortcut(shortcut, Path.Combine(install, "LanTrans.exe"), Path.Combine(install, "LanTrans.ico"));
        Assert(File.Exists(shortcut) && new FileInfo(shortcut).Length > 0, "Installer shortcut missing.");
        Console.WriteLine("PASS isolated installer extraction, versioned payload, stable launcher and Windows shortcut creation");
        string startupKey = @"Software\LanTransTests\Startup-" + Guid.NewGuid().ToString("N");
        string startupTarget = Path.Combine(install, "LanTrans.exe");
        try {
            using (var run = Registry.CurrentUser.CreateSubKey(startupKey)) {
                StartupRegistration.Enable(run, startupTarget);
                Assert((string)run.GetValue("LanTrans") == "\"" + startupTarget + "\" --start-hidden", "Startup must quote the stable launcher and start in tray.");
                StartupRegistration.Remove(run, startupTarget);
                Assert(run.GetValue("LanTrans") == null, "Owned startup registration must be removed on uninstall.");
                string other = "\"C:\\Other Edition\\LanTrans.exe\" --start-hidden";
                run.SetValue("LanTrans", other);
                StartupRegistration.Remove(run, startupTarget);
                Assert((string)run.GetValue("LanTrans") == other, "Uninstall must preserve startup owned by another edition.");
            }
        } finally { Registry.CurrentUser.DeleteSubKeyTree(startupKey, false); }
        Assert(Launcher.StartupArguments(new string[0]) == "" && Launcher.StartupArguments(new[] { "--start-hidden" }) == "--start-hidden", "Launcher must forward the startup flag.");
        Refuse(() => Launcher.StartupArguments(new[] { "--start-hidden", "extra" }));
        using (var started = Launcher.Launch(install, "0.1.8", Launcher.StartupArguments(new[] { "--start-hidden" }))) Assert(started.WaitForExit(5000) && started.ExitCode == 0, "Startup launch failed.");
        Assert(File.Exists(Path.Combine(Path.GetDirectoryName(Launcher.VersionPath(install, "0.1.8")), "started-hidden")), "Stable launcher did not forward the hidden-start argument to the application.");
        Console.WriteLine("PASS isolated startup registration, argument forwarding and ownership-aware uninstall cleanup");
        var pending = new XElement("installation", new XAttribute("current", "0.1.9"), new XAttribute("previous", "0.1.8"), new XAttribute("pending", "health"));
        Assert((string)Launcher.Recover(pending, path => false).Attribute("current") == "0.1.8", "Interrupted update must roll back.");
        Assert((string)Launcher.Recover(pending, path => true).Attribute("current") == "0.1.9", "Healthy interrupted update must commit.");
        for (int scenario = 0; scenario < 3; scenario++) {
            Console.WriteLine("Update transaction scenario " + scenario);
            string root = Path.Combine(directory, "transaction-" + scenario);
            string baseline = Launcher.VersionPath(root, "0.1.8"); Directory.CreateDirectory(Path.GetDirectoryName(baseline)); File.Copy(old, baseline);
            File.WriteAllText(Path.Combine(Path.GetDirectoryName(baseline), "release.xml"), Sign(baseline, "0.1.8", key));
            File.Copy(Path.Combine(directory,"LanTrans.Engine.dll"),Path.Combine(Path.GetDirectoryName(baseline),"LanTrans.Engine.dll"));
            string nextDirectory=Path.GetDirectoryName(Launcher.VersionPath(root,"0.1.9"));Directory.CreateDirectory(nextDirectory);
            File.Copy(Path.Combine(directory,"LanTrans.Engine.dll"),Path.Combine(nextDirectory,"LanTrans.Engine.dll"));
            Release.AtomicXml(Path.Combine(root, "current.xml"), new XElement("installation", new XAttribute("current", "0.1.8")));
            string job = Path.Combine(Release.UpdateRoot, "test-" + Guid.NewGuid().ToString("N")); Directory.CreateDirectory(job);
            string payload = Path.Combine(job, "payload.exe"); File.Copy(Path.Combine(directory, scenario == 1 ? "failed.exe" : "next.exe"), payload);
            File.WriteAllText(Path.Combine(job, "release.xml"), Sign(payload, "0.1.9", key));
            if (scenario == 2) { string target = Launcher.VersionPath(root, "0.1.9"); Directory.CreateDirectory(target); }
            int port;var probe=new System.Net.Sockets.TcpListener(System.Net.IPAddress.Any,0);probe.Start();port=((System.Net.IPEndPoint)probe.LocalEndpoint).Port;probe.Stop();
            string parentArguments="--parent \""+job+"\" "+port;
            if(scenario==0) parentArguments+=" \""+Process.GetCurrentProcess().MainModule.FileName+"\" \""+root+"\"";
            using (var parent = Process.Start(new ProcessStartInfo(baseline, parentArguments) { UseShellExecute = false, CreateNoWindow = true })) {
                string request = Path.Combine(job, "request.xml");
                var deadline = DateTime.UtcNow.AddSeconds(10);
                while (!File.Exists(request) && DateTime.UtcNow < deadline) Thread.Sleep(50);
                if (scenario == 0) {
                    string outcome=Path.Combine(job,"fixture-result");deadline=DateTime.UtcNow.AddSeconds(40);
                    while(!File.Exists(outcome)&&DateTime.UtcNow<deadline) Thread.Sleep(50);
                    Assert(File.Exists(outcome)&&File.ReadAllText(outcome)=="ok","Real parent -> update helper -> child transaction failed: "+(File.Exists(outcome)?File.ReadAllText(outcome):"timeout"));
                } else Refuse(() => { try { Launcher.Apply(root, request); } catch (Exception error) { Console.WriteLine(error.Message); Console.WriteLine(error.StackTrace); throw; } });
                parent.WaitForExit(5000);
            }
            var state = Release.ReadXml(File.ReadAllText(Path.Combine(root, "current.xml")));
            Assert((string)state.Attribute("current") == (scenario == 0 ? "0.1.9" : "0.1.8"), "Update commit/rollback mismatch.");
            if (scenario != 0) { var deadline = DateTime.UtcNow.AddSeconds(5); string marker = Path.Combine(Path.GetDirectoryName(baseline), "restored"); while (!File.Exists(marker) && DateTime.UtcNow < deadline) Thread.Sleep(50); Assert(File.Exists(marker), "Failed update did not relaunch previous version."); }
        }
        Console.WriteLine("PASS real update transaction, original-process handshake, healthy commit, failed-start rollback, failed-copy rollback and crash recovery");
        return 0;
    }
}
