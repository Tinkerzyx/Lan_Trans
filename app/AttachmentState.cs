using System.Xml.Linq;

namespace LanTrans {
    internal static class AttachmentState {
        internal static void MergeFiles(XElement previous, XElement updated) {
            var previousFiles = previous.Element("files");
            if (previousFiles != null && string.IsNullOrEmpty((string)updated.Element("files")))
                updated.SetElementValue("files", previousFiles.Value);
        }
    }
}
