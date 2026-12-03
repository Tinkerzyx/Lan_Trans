using System;
using System.IO;
using System.Runtime.InteropServices;
using System.Text;
using System.Threading;
using System.Threading.Tasks;
using System.Xml.Linq;

namespace LanTrans {
    internal sealed class NativeEngine : IDisposable {
        private readonly SemaphoreSlim gate = new SemaphoreSlim(1, 1);
        private bool disposed;
        public bool IsRunning { get; private set; }

        private static class Api {
            [DllImport("kernel32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
            private static extern IntPtr LoadLibraryEx(string path, IntPtr file, uint flags);
            [DllImport("kernel32.dll", CharSet = CharSet.Ansi, ExactSpelling = true, SetLastError = true)]
            private static extern IntPtr GetProcAddress(IntPtr module, string name);
            [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate IntPtr NoArguments();
            [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate IntPtr PortArgument(int port);
            [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate IntPtr VisibilityArgument(uint visible);
            [UnmanagedFunctionPointer(CallingConvention.Cdecl, CharSet = CharSet.Unicode)] private delegate IntPtr NameArgument([MarshalAs(UnmanagedType.LPWStr)] string name);
            [UnmanagedFunctionPointer(CallingConvention.Cdecl, CharSet = CharSet.Unicode)] private delegate IntPtr DiscoverArguments([MarshalAs(UnmanagedType.LPWStr)] string address, int port);
            [UnmanagedFunctionPointer(CallingConvention.Cdecl, CharSet = CharSet.Unicode)] private delegate IntPtr ReceiveArguments([MarshalAs(UnmanagedType.LPWStr)] string id, [MarshalAs(UnmanagedType.LPWStr)] string directory);
            [UnmanagedFunctionPointer(CallingConvention.Cdecl, CharSet = CharSet.Unicode)] private delegate IntPtr SendArguments([MarshalAs(UnmanagedType.LPWStr)] string peer, [MarshalAs(UnmanagedType.LPWStr)] string body,
                [MarshalAs(UnmanagedType.LPArray, ArraySubType = UnmanagedType.LPWStr, SizeParamIndex = 3)] string[] paths, int count);
            [UnmanagedFunctionPointer(CallingConvention.Cdecl, CharSet = CharSet.Unicode)] private delegate IntPtr ControlArguments([MarshalAs(UnmanagedType.LPWStr)] string peer, [MarshalAs(UnmanagedType.LPWStr)] string body, [MarshalAs(UnmanagedType.LPWStr)] string image);
            [UnmanagedFunctionPointer(CallingConvention.Cdecl)] private delegate void FreeArgument(IntPtr value);
            private static readonly IntPtr module;
            private static readonly PortArgument start;
            private static readonly VisibilityArgument visibility;
            private static readonly NoArguments stop, snapshot, refresh;
            private static readonly NameArgument profile, cancel, printPolicy, releaseControls, inspectAttachment;
            private static readonly ControlArguments control;
            private static readonly DiscoverArguments discover;
            private static readonly ReceiveArguments receive;
            private static readonly ReceiveArguments sendImage;
            private static readonly SendArguments send;
            private static readonly FreeArgument free;
            private static T Export<T>(string name) where T : class {
                IntPtr address = GetProcAddress(module, name);
                if (address == IntPtr.Zero) throw new IOException("内置引擎缺少接口：" + name);
                return (T)(object)Marshal.GetDelegateForFunctionPointer(address, typeof(T));
            }
            static Api() {
                string path = RuntimeAssets.EnsureEnginePath();
                module = LoadLibraryEx(path, IntPtr.Zero, 0x00000008);
                if (module == IntPtr.Zero)
                    throw new IOException("无法加载内置引擎：" + path + "（系统错误 " + Marshal.GetLastWin32Error() + "）");
                start = Export<PortArgument>("LT_Start"); stop = Export<NoArguments>("LT_Stop");
                visibility = Export<VisibilityArgument>("LT_SetVisible");
                snapshot = Export<NoArguments>("LT_GetSnapshot"); refresh = Export<NoArguments>("LT_Refresh");
                inspectAttachment = Export<NameArgument>("LT_InspectAttachment");
                profile = Export<NameArgument>("LT_SetProfile"); cancel = Export<NameArgument>("LT_CancelTransfer");
                printPolicy = Export<NameArgument>("LT_SetPrintPolicy"); control = Export<ControlArguments>("LT_SendControl");
                releaseControls = Export<NameArgument>("LT_ReleaseControls");
                discover = Export<DiscoverArguments>("LT_Discover"); receive = Export<ReceiveArguments>("LT_ReceiveFiles");
                sendImage = Export<ReceiveArguments>("LT_SendImage");
                send = Export<SendArguments>("LT_SendMessage"); free = Export<FreeArgument>("LT_Free");
            }
            internal static IntPtr LT_Start(int port) { return start(port); }
            internal static IntPtr LT_Stop() { return stop(); }
            internal static IntPtr LT_GetSnapshot() { return snapshot(); }
            internal static IntPtr LT_Refresh() { return refresh(); }
            internal static IntPtr LT_InspectAttachment(string path) { return inspectAttachment(path); }
            internal static IntPtr LT_SetVisible(uint value) { return visibility(value); }
            internal static IntPtr LT_Discover(string address, int port) { return discover(address, port); }
            internal static IntPtr LT_SetProfile(string name) { return profile(name); }
            internal static IntPtr LT_SetPrintPolicy(string value) { return printPolicy(value); }
            internal static IntPtr LT_ReleaseControls(string value) { return releaseControls(value); }
            internal static IntPtr LT_SendControl(string peer, string body, string image) { return control(peer, body, image); }
            internal static IntPtr LT_ReceiveFiles(string id, string directory) { return receive(id, directory); }
            internal static IntPtr LT_SendImage(string peer, string path) { return sendImage(peer, path); }
            internal static IntPtr LT_CancelTransfer(string id) { return cancel(id); }
            internal static IntPtr LT_SendMessage(string peer, string body, string[] paths, int count) { return send(peer, body, paths, count); }
            internal static void LT_Free(IntPtr value) { free(value); }
        }

        private static XElement Result(IntPtr pointer) {
            if (pointer == IntPtr.Zero) throw new OutOfMemoryException("核心无法分配返回数据。");
            try {
                int length = 0;
                while (Marshal.ReadByte(pointer, length) != 0) {
                    if (++length > 16 * 1024 * 1024) throw new IOException("核心返回数据超出容量限制。");
                }
                byte[] bytes = new byte[length];
                Marshal.Copy(pointer, bytes, 0, length);
                XElement response = XElement.Parse(Encoding.UTF8.GetString(bytes));
                if ((string)response.Attribute("ok") == "0") throw new IOException((string)response.Attribute("error"));
                return response;
            } finally { Api.LT_Free(pointer); }
        }

        private async Task<XElement> Execute(Func<IntPtr> operation) {
            await gate.WaitAsync();
            try {
                if (disposed) throw new ObjectDisposedException("NativeEngine");
                return await Task.Run(() => Result(operation()));
            } finally { gate.Release(); }
        }

        public Task<XElement> Start(int port) {
            return Execute(() => {
                var started = Result(Api.LT_Start(port));
                IsRunning = true;
                if ((string)started.Attribute("api") != "4") {
                    Result(Api.LT_Stop()); IsRunning = false;
                    throw new IOException("引擎版本与当前程序不一致，请重新获取完整的 LanTrans.exe。");
                }
                return Api.LT_GetSnapshot();
            });
        }
        public Task<XElement> InspectAttachment(string path) { return Task.Run(() => Result(Api.LT_InspectAttachment(path))); }
        public Task<XElement> Snapshot() { return Execute(Api.LT_GetSnapshot); }
        public Task<XElement> Refresh() { return Execute(Api.LT_Refresh); }
        public Task<XElement> SetVisible(bool value) { return Execute(() => Api.LT_SetVisible(value ? 1u : 0u)); }
        public Task<XElement> Discover(string address, int port) { return Execute(() => Api.LT_Discover(address, port)); }
        public Task<XElement> SetProfile(string name) { return Execute(() => Api.LT_SetProfile(name)); }
        public Task<XElement> SetPrintPolicy(bool enabled) { return Execute(() => Api.LT_SetPrintPolicy(enabled ? "image" : "off")); }
        public Task<XElement> ReleaseControls(string ids) { return Execute(() => Api.LT_ReleaseControls(ids)); }
        public Task<XElement> SendControl(string peer, XElement value, string image = "") { return Execute(() => Api.LT_SendControl(peer, value.ToString(SaveOptions.DisableFormatting), image)); }
        public Task<XElement> ReceiveFiles(string messageId, string directory) { return Execute(() => Api.LT_ReceiveFiles(messageId, directory)); }
        public Task<XElement> SendImage(string peerId, string path) { return Execute(() => Api.LT_SendImage(peerId, path)); }
        public Task<XElement> CancelTransfer(string messageId) { return Execute(() => Api.LT_CancelTransfer(messageId)); }
        public Task<XElement> SendMessage(string peerId, string body, string[] paths) {
            return Execute(() => Api.LT_SendMessage(peerId, body, paths, paths.Length));
        }
        public Task<XElement> Stop() {
            return Execute(() => {
                IntPtr result = Api.LT_Stop();
                IsRunning = false;
                return result;
            });
        }
        public void Dispose() {
            gate.Wait();
            try {
                if (disposed) return;
                if (IsRunning) { Result(Api.LT_Stop()); IsRunning = false; }
                disposed = true;
            } finally { gate.Release(); }
        }
    }
}
