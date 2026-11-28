using System;
using System.Collections.Generic;
using System.ComponentModel;
using System.IO;
using System.Runtime.InteropServices;

namespace LanTrans {
    internal sealed class PrinterJob {
        internal int Id, Position;
        internal uint Flags;
        internal string Detail;
    }
    internal interface IPrintBackend {
        NativePhotoPrinter.PrintResult Submit(string image, PhotoPrintProfile profile, bool autoRotate, Action<int> started);
        List<PrinterJob> Queue(string printer);
    }
    internal sealed class WindowsPrintBackend : IPrintBackend {
        [StructLayout(LayoutKind.Sequential)] private struct SystemTime { internal ushort Year, Month, DayOfWeek, Day, Hour, Minute, Second, Milliseconds; }
        [StructLayout(LayoutKind.Sequential)] private struct JobInfo {
            internal uint Id; internal IntPtr Printer, Machine, User, Document, DataType, StatusText;
            internal uint Status, Priority, Position, TotalPages, PagesPrinted; internal SystemTime Submitted;
        }
        [DllImport("winspool.drv", CharSet = CharSet.Unicode, SetLastError = true)] private static extern bool OpenPrinter(string name, out IntPtr printer, IntPtr defaults);
        [DllImport("winspool.drv")] private static extern bool ClosePrinter(IntPtr printer);
        [DllImport("winspool.drv", CharSet = CharSet.Unicode, SetLastError = true)] private static extern bool EnumJobs(IntPtr printer, uint first, uint count, uint level, IntPtr buffer, uint size, out uint needed, out uint returned);
        public NativePhotoPrinter.PrintResult Submit(string image, PhotoPrintProfile profile, bool autoRotate, Action<int> started) { return NativePhotoPrinter.Print(image, profile, started, autoRotate); }
        public List<PrinterJob> Queue(string name) {
            IntPtr printer; if (!OpenPrinter(name, out printer, IntPtr.Zero)) throw new Win32Exception(Marshal.GetLastWin32Error());
            IntPtr buffer = IntPtr.Zero;
            try {
                uint size, count; bool success = EnumJobs(printer, 0, 4096, 1, IntPtr.Zero, 0, out size, out count);
                if (size == 0) { int error = Marshal.GetLastWin32Error(); if (!success && error != 0 && error != 122) throw new Win32Exception(error); return new List<PrinterJob>(); }
                if (size > 32 * 1024 * 1024) throw new IOException("打印队列数据过大。");
                buffer = Marshal.AllocHGlobal((int)size);
                if (!EnumJobs(printer, 0, 4096, 1, buffer, size, out size, out count)) throw new Win32Exception(Marshal.GetLastWin32Error());
                int step = Marshal.SizeOf(typeof(JobInfo)); var result = new List<PrinterJob>();
                for (int i = 0; i < count; i++) {
                    var job = (JobInfo)Marshal.PtrToStructure(IntPtr.Add(buffer, i * step), typeof(JobInfo));
                    result.Add(new PrinterJob { Id = (int)job.Id, Position = (int)job.Position, Flags = job.Status, Detail = Marshal.PtrToStringUni(job.StatusText) ?? "" });
                }
                return result;
            } finally { if (buffer != IntPtr.Zero) Marshal.FreeHGlobal(buffer); ClosePrinter(printer); }
        }
    }
}
