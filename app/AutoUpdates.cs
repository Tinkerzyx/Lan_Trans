using System;
using System.Diagnostics;
using System.IO;
using System.Linq;
using System.Threading.Tasks;
using System.Windows;
using System.Windows.Threading;
using System.Xml.Linq;
using LanTrans.Distribution;

namespace LanTrans {
    internal sealed partial class Shell {
        private readonly DispatcherTimer updateTimer = new DispatcherTimer { Interval = TimeSpan.FromSeconds(20) };
        private Release downloadedRelease;
        private string updateDirectory;
        private bool checkingUpdate, applyingUpdate;
        private bool printingImage;
        private DateTime nextUpdateCheck = DateTime.MinValue;
        private static bool Installed() {
            string executable = Process.GetCurrentProcess().MainModule.FileName;
            return String.Equals(executable, Path.Combine(Release.InstallRoot, "versions", ProductVersion.Number, "LanTrans.exe"), StringComparison.OrdinalIgnoreCase) && File.Exists(Path.Combine(Release.InstallRoot, "LanTrans.exe"));
        }
        private void StartUpdates() {
            if (!Installed()) return;
            updateTimer.Tick += async delegate { await UpdateTick(); };
            window.Closed += delegate { updateTimer.Stop(); };
            updateTimer.Start();
        }
        internal static bool UpdateSafe(XElement state) {
            return !state.Element("messages").Elements("message").Any(node => {
                if ((string)node.Attribute("kind") == "control" || (string)node.Attribute("kind") == "repair") return false;
                string transfer = (string)node.Attribute("transfer"), delivery = (string)node.Attribute("delivery");
                return transfer == "offered" || transfer == "transferring" || delivery == "queued" || delivery == "negotiating" || delivery == "sending";
            });
        }
        private bool HasUpdateDraft() { return printingImage || configuringPrint || choosingPrint || requestingPrint > 0 || (remotePrint != null && (remotePrint.IsSubmitting || remotePrint.IsReceiving)) || sending || processingImages || composingText || attachments.Count > 0 || !String.IsNullOrEmpty(Find<System.Windows.Controls.TextBox>("MessageInput").Text) || drafts.Values.Any(value => !String.IsNullOrEmpty(value)); }
        private async Task UpdateTick() {
            if (checkingUpdate || applyingUpdate || quitting || !core.IsRunning) return;
            checkingUpdate = true;
            try {
                if (downloadedRelease == null && DateTime.UtcNow >= nextUpdateCheck) {
                    nextUpdateCheck = DateTime.UtcNow.AddMinutes(5);
                    var release = await Task.Run(() => Release.Fetch(Release.PublicKey()));
                    if (Release.VersionNumber(release.Version) > Release.VersionNumber(ProductVersion.Number)) {
                        updateDirectory = Path.Combine(Release.UpdateRoot, Guid.NewGuid().ToString("N"));
                        await Task.Run(() => release.Download(updateDirectory));
                        downloadedRelease = release;
                        Notice("新版 " + release.Version + " 已下载并验证，将在附件传输和草稿处理完成后自动更新。");
                    }
                }
                if (downloadedRelease == null || polling || HasUpdateDraft()) return;
                if (!UpdateSafe(await core.Snapshot())) return;
                if (quitting || HasUpdateDraft()) return;
                if (!SaveHistory()) return;
                applyingUpdate = true; window.IsEnabled = false; timer.Stop();
                try {
                    using (var process = Process.GetCurrentProcess()) {
                        var request = new XElement("update", new XAttribute("pid", process.Id), new XAttribute("started", process.StartTime.ToUniversalTime().Ticks), new XAttribute("port", port), new XAttribute("hidden", !window.IsVisible));
                        string requestPath = Path.Combine(updateDirectory, "request.xml"); request.Save(requestPath);
                        UpdateProcess.Start(Path.Combine(Release.InstallRoot, "LanTrans.exe"), "--apply-update \"" + requestPath + "\"");
                    }
                    bool ready = false;
                    for (int attempt = 0; attempt < 100; attempt++) { if (File.Exists(Path.Combine(updateDirectory, "ready"))) { ready = true; break; } await Task.Delay(100); }
                    if (!ready) throw new IOException("更新助手未就绪，继续使用当前版本。");
                    var finalState = await core.Snapshot();
                    ApplyState(finalState);
                    if (!UpdateSafe(finalState)) throw new IOException("发现新的附件会话，推迟更新以保护传输。");
                    if (!SaveHistory()) throw new IOException("聊天记录尚未安全保存，更新已推迟。");
                    await Quit();
                    if (!quitting) throw new IOException("主程序未能安全停止，更新已推迟。");
                } catch {
                    File.WriteAllText(Path.Combine(updateDirectory, "cancelled"), "cancelled");
                    downloadedRelease = null;
                    throw;
                } finally { if (!quitting) { applyingUpdate = false; window.IsEnabled = true; timer.Start(); } }
            } catch (Exception error) {
                try { Directory.CreateDirectory(Release.UpdateRoot); File.AppendAllText(Path.Combine(Release.UpdateRoot, "client.log"), DateTime.UtcNow.ToString("o") + " " + error.Message + Environment.NewLine); } catch (IOException) { } catch (UnauthorizedAccessException) { }
                nextUpdateCheck = DateTime.UtcNow.AddMinutes(5);
            } finally { checkingUpdate = false; }
        }
        private void MarkUpdateHealthy() {
            string path = Program.HealthFile;
            if (path == null) return;
            if (!Release.Inside(path, Release.UpdateRoot)) throw new IOException("更新健康检查路径无效。");
            Release.AtomicXml(path, new XElement("healthy", new XAttribute("version", ProductVersion.Number), new XAttribute("pid", Process.GetCurrentProcess().Id)));
            window.IsEnabled = true;
        }
    }
}
