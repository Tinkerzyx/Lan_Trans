using System;
using System.Collections.Generic;
using System.IO;
using System.Linq;
using System.Threading;
using System.Xml.Linq;
using LanTrans;
class TransferJournalTests {
    static void Check(bool ok,string message){if(!ok)throw new Exception(message);}
    static void Idle(TransferJournal journal){for(int i=0;!journal.Idle&&i<1000;i++)Thread.Sleep(10);Check(journal.Idle,"bounded test journal drain");}
    static int Main(string[] args){try{
        string root=Path.GetFullPath(args[0]);Directory.CreateDirectory(root);
        string log=Path.Combine(root,"journal");var j=new TransferJournal(log);
        for(int batch=0;batch<100;batch++){
            for(int i=0;i<16;i++)j.Record("native",new Dictionary<string,ulong>{{"category",6},{"offer",900},{"packet",901},{"command",0xc00862},{"suite",0x41900004},{"done",(ulong)(batch*16+i)}});
            Idle(j);
        }
        Check(j.Report().Contains("\"done\":\"1599\""),"latest transfer progress exported");
        foreach(string file in Directory.GetFiles(log,"*.jsonl"))Check(new FileInfo(file).Length<=262144,"bounded rotated logs");
        Check(File.Exists(Path.Combine(log,"file-transfer.previous.jsonl")),"disk rotation occurred");
        var reopened=new TransferJournal(log);Idle(reopened);
        Check(reopened.Report().Contains("\"done\":\"1599\""),"cross-start export retains prior session");
        string good=reopened.Report().Split('\n').Last(s=>s.StartsWith("{"));
        File.AppendAllText(Path.Combine(log,"file-transfer.jsonl"),good.Substring(0,good.Length-1)+",\"path\":\"never-export-sensitive\"}\n");
        Check(!reopened.Report().Contains("never-export-sensitive"),"unknown disk field rejected");
        reopened.Record("native",new Dictionary<string,ulong>{{"path",999}});
        Check(!reopened.Report().Contains("\"path\""),"unknown memory field rejected");
        reopened.Observe(XElement.Parse("<state><transferDiagnostics dropped='72'><trace sequence='1' category='24' advertised_status='333' command='12585058' path='private' elapsed='99'/></transferDiagnostics></state>"));
        Check(reopened.Report().Contains("\"dropped\":\"72\"")&&reopened.Report().Contains("\"advertised_status\":\"333\"")&&reopened.Report().Contains("\"category\":\"24\"")&&!reopened.Report().Contains("private"),"native whitelist, advertised capability, query and loss counter");Idle(reopened);
        reopened.Observe(XElement.Parse("<state><transferDiagnostics dropped='0'><trace sequence='2' category='25' io_phase='5' io_inflight='1' io_active_ms='1234' io_recv_idle_ms='2345'/><trace sequence='3' category='26' io_max_ms='3456' io_max_phase='5' io_flush_ms='3456' io_calls='44' io_slow_calls='1'/></transferDiagnostics></state>"));Idle(reopened);
        reopened.Observe(XElement.Parse("<state><transferDiagnostics dropped='0'><trace sequence='4' category='26' io_recv_count='10' io_first_recv_ms='9' io_gap_max_ms='2500' io_gap_start_tick='10000' io_gap_end_tick='12500' io_gap_start_done='128' io_gap_end_done='256' io_gap_phase='8' io_gap_phase_ms='2490' io_gap_mask='260' io_gap_uncovered_ms='10' io_metadata_ms='2490' io_process_ms='10' io_result='0' io_os_error='6'/></transferDiagnostics></state>"));Idle(reopened);
        var diagnosticsReopened=new TransferJournal(log);Idle(diagnosticsReopened);
        Check(diagnosticsReopened.Report().Contains("\"io_gap_max_ms\":\"2500\"")&&diagnosticsReopened.Report().Contains("\"io_gap_end_done\":\"256\"")&&diagnosticsReopened.Report().Contains("\"io_os_error\":\"6\""),"R6J recv gap/body/metadata numeric fields survive disk reopen");
        Check(diagnosticsReopened.Report().Contains("\"io_active_ms\":\"1234\"")&&diagnosticsReopened.Report().Contains("\"io_flush_ms\":\"3456\"")&&diagnosticsReopened.Report().Contains("\"category\":\"26\""),"receiver phase/summary native to disk and reopen");
        string bad=Path.Combine(root,"not-directory");File.WriteAllText(bad,"fixture");var failed=new TransferJournal(bad);Idle(failed);
        failed.Record("action",new Dictionary<string,ulong>{{"operation",2}});Idle(failed);
        Check(failed.Report().Contains("write_failed")&&failed.Report().Contains("\"operation\":\"2\""),"write failure preserves memory and caller");
        var pressure=new TransferJournal(Path.Combine(root,"pressure"));
        for(int i=0;i<10000;i++)pressure.Record("native",new Dictionary<string,ulong>{{"category",6},{"done",(ulong)i}});
        Idle(pressure);string report=pressure.Report();
        Check(report.Contains("memory_evicted=")&&!report.Contains("disk_dropped=0,"),"pressure loss explicitly counted");
        Check(report.Split('\n').Count(s=>s.StartsWith("{"))==128&&report.Contains("\"done\":\"9999\""),"pressure bounded newest memory survives");
        Console.WriteLine("PASS Windows bounded journal: rotation, cross-start, whitelist, dropped counts, disk failure isolation");return 0;
    }catch(Exception e){Console.Error.WriteLine(e.Message);return 1;}}
}
