using System;
using System.IO;
using LanTrans.Distribution;
internal static class OnlineUpdateProbe {
    private static int Main(string[] args) {
        try {
            var release = Release.Fetch(Release.PublicKey());
            if (release.Version != args[1]) throw new InvalidDataException("Unexpected public version.");
            string payload = release.Download(args[0]);
            Console.WriteLine("PASS actual client HTTPS feed, pinned RSA signature, payload download, size, SHA256 and embedded version: " + release.Version);
            return 0;
        } catch (Exception error) { Console.Error.WriteLine(error); return 1; }
    }
}
