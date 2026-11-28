using System;
using System.Collections;
using System.Diagnostics;
using System.IO;
using System.Net;
using System.Net.Sockets;
using System.Reflection;
using System.Runtime.InteropServices;

internal static class NetworkRepairTests {
    private static object Get(object target,string name){return target.GetType().InvokeMember(name,BindingFlags.GetProperty,null,target,null);}
    private static object Call(object target,string name,params object[] args){return target.GetType().InvokeMember(name,BindingFlags.InvokeMethod,null,target,args);}
    private static void Set(object target,string name,object value){target.GetType().InvokeMember(name,BindingFlags.SetProperty,null,target,new[]{value});}
    private static int Main(){
        var listener=new TcpListener(IPAddress.Loopback,0);listener.Start();int port=((IPEndPoint)listener.LocalEndpoint).Port;listener.Stop();
        string blockedName="LanTrans network test block "+Guid.NewGuid().ToString("N");
        object policy=Activator.CreateInstance(Type.GetTypeFromProgID("HNetCfg.FwPolicy2")),rules=Get(policy,"Rules");
        try {
            LanTrans.LanNetwork.Repair(port);LanTrans.LanNetwork.Repair(port);
            foreach(int protocol in new[]{6,17}){
                int matches=0;
                foreach(object rule in (IEnumerable)rules)try {
                    if((string)Get(rule,"Name")!=LanTrans.LanNetwork.RuleName(port,protocol))continue;matches++;
                    if((int)Get(rule,"Protocol")!=protocol || (string)Get(rule,"LocalPorts")!=port.ToString() || (string)Get(rule,"RemoteAddresses")!="LocalSubnet" || (int)Get(rule,"Profiles")!=7 || (int)Get(rule,"Action")!=1 || (int)Get(rule,"Direction")!=1 || !(bool)Get(rule,"Enabled") || (bool)Get(rule,"EdgeTraversal") || !String.IsNullOrEmpty((string)Get(rule,"ApplicationName")))throw new Exception("Wrong firewall scope");
                } finally {Marshal.FinalReleaseComObject(rule);}
                if(matches!=1)throw new Exception("Repair duplicated or omitted a rule");
            }
            Console.WriteLine("PASS real Windows firewall repair: TCP+UDP, one test port, LocalSubnet only, all profiles, update-independent, idempotent");
            object block=Activator.CreateInstance(Type.GetTypeFromProgID("HNetCfg.FWRule"));
            try {
                Set(block,"Name",blockedName);Set(block,"Protocol",6);Set(block,"LocalPorts",port.ToString());Set(block,"ApplicationName",Process.GetCurrentProcess().MainModule.FileName);Set(block,"Profiles",7);Set(block,"Direction",1);Set(block,"Action",0);Set(block,"Enabled",true);Call(rules,"Add",block);
                bool detected=false;try{LanTrans.LanNetwork.Repair(port);}catch(IOException error){detected=error.Message.Contains("明确阻止");}if(!detected)throw new Exception("Explicit block was not diagnosed");
                if(!(bool)Get(block,"Enabled")||(int)Get(block,"Action")!=0)throw new Exception("Repair changed an explicit block");
            }finally{Marshal.FinalReleaseComObject(block);}
            Console.WriteLine("PASS existing explicit application block is diagnosed and preserved");return 0;
        }catch(Exception error){Console.Error.WriteLine(error);return 1;}
        finally {Call(rules,"Remove",blockedName);foreach(int protocol in new[]{6,17})Call(rules,"Remove",LanTrans.LanNetwork.RuleName(port,protocol));Marshal.FinalReleaseComObject(rules);Marshal.FinalReleaseComObject(policy);}
    }
}
