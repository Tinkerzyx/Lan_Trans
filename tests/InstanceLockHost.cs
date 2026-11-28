using System;
using System.Threading;

internal static class InstanceLockHost {
    private static int Main(string[] arguments) {
        Mutex instance;
        bool acquired = LanTrans.RuntimeAssets.TryAcquireInstance(out instance);
        if (!acquired) return arguments[0] == "reject" ? 0 : 1;
        using (instance) {
            if (arguments[0] == "reject") return 1;
            Console.WriteLine("locked");
            Console.Out.Flush();
            Console.ReadLine();
        }
        return 0;
    }
}
