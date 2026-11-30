using System;
using System.Xml.Linq;

// Reduced fixture of Program.ApplyState's pre-12B merge branch (1cb0343).
// Compile only into the offline regression executable, never the application.
namespace LanTrans {
    internal static class AttachmentState {
        internal static void MergeFiles(XElement previous, XElement updated) {
            if (String.IsNullOrEmpty((string)updated.Element("files")) && previous.Element("files") != null)
                updated.Element("files").Value = previous.Element("files").Value;
        }
    }
}
