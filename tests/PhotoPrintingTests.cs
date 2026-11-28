using System;
using System.Drawing;
using System.Drawing.Imaging;
using System.IO;
using LanTrans;

internal static class PhotoPrintingTests {
    private static void Check(bool value, string message) { if (!value) throw new Exception(message); }
    private static void Reject(Action action) { bool refused = false; try { action(); } catch (IOException) { refused = true; } Check(refused, "Invalid printer settings were accepted"); }
    private static int Main(string[] args) {
        try {
            string directory = args[0], source = Path.Combine(directory, "original.png");
            Directory.CreateDirectory(directory);
            using (var bitmap = new Bitmap(257, 129, PixelFormat.Format32bppArgb)) {
                bitmap.SetPixel(10, 10, Color.FromArgb(128, 255, 0, 0)); bitmap.Save(source, ImageFormat.Png);
            }
            using (var original = NativePhotoPrinter.LoadOriginal(source)) {
                Check(original.Width == 257 && original.Height == 129, "Printing must use original image dimensions");
                Check(original.PixelFormat == PixelFormat.Format24bppRgb && original.GetPixel(0, 0).ToArgb() == Color.White.ToArgb(), "Transparency must print on white");
                var pixel = original.GetPixel(10, 10); Check(pixel.R >= 250 && pixel.G >= 120 && pixel.G <= 135 && pixel.B >= 120 && pixel.B <= 135, "Alpha compositing must preserve photo color");
            }
            using(var bitmap=new Bitmap(7,3)) { NativePhotoPrinter.RotateForPrint(bitmap,false); Check(bitmap.Width==7&&bitmap.Height==3,"Disabled auto rotation must preserve landscape"); NativePhotoPrinter.RotateForPrint(bitmap,true); Check(bitmap.Width==3&&bitmap.Height==7,"Enabled auto rotation must turn landscape portrait"); NativePhotoPrinter.RotateForPrint(bitmap,true); Check(bitmap.Width==3&&bitmap.Height==7,"Portrait must remain portrait"); }
            foreach (var size in new[] { new Size(4000, 3000), new Size(3000, 4000), new Size(100, 100) }) {
                Rectangle fit = NativePhotoPrinter.Fit(size.Width, size.Height, 5000, 7000, 600, 1200);
                Check(fit.X >= 0 && fit.Y >= 0 && fit.Right <= 5000 && fit.Bottom <= 7000, "Photo must fit inside the printable page");
                Check(Math.Abs((fit.Width / 600.0) / (fit.Height / 1200.0) - (double)size.Width / size.Height) < .001, "Unequal printer DPI must not distort the photo");
                Check(Math.Abs(2 * fit.X + fit.Width - 5000) <= 1 && Math.Abs(2 * fit.Y + fit.Height - 7000) <= 1, "Photo must be centered");
            }
            var profile = PhotoPrintProfile.Load(args[1]); string roundTrip = Path.Combine(directory, "profile.xml"); profile.Save(roundTrip);
            var loaded = PhotoPrintProfile.Load(roundTrip);
            Check(Convert.ToBase64String(loaded.Mode) == Convert.ToBase64String(profile.Mode), "Full Epson private settings must survive saving");
            byte[] alternate = (byte[])profile.Mode.Clone(); alternate[76] = 2; alternate[78] = 1; alternate[86] = 2; NativePhotoPrinter.CheckMode(alternate);
            byte[] corrupt = (byte[])profile.Mode.Clone(); corrupt[76] = 3; Reject(() => NativePhotoPrinter.CheckMode(corrupt));
            corrupt = (byte[])profile.Mode.Clone(); corrupt[86] = 0; Reject(() => NativePhotoPrinter.CheckMode(corrupt));
            corrupt = new byte[100]; Reject(() => NativePhotoPrinter.CheckMode(corrupt));
            loaded.DriverVersion = "other-driver"; Reject(() => NativePhotoPrinter.Validate(loaded));
            Check(Convert.ToBase64String(NativePhotoPrinter.Validate(profile)) == Convert.ToBase64String(profile.Mode), "Driver must accept the exact captured A4 photo configuration");
            Console.WriteLine("PASS original pixels, white alpha background, non-square DPI layout, centering, full preset round-trip, invalid settings/driver rejection and real L805 validation; no print jobs submitted");
            Console.WriteLine(NativePhotoPrinter.InspectDevice(profile)); return 0;
        } catch (Exception error) { Console.Error.WriteLine(error); return 1; }
    }
}
