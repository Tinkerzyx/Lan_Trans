using System;
using System.IO;
using System.Linq;
using System.Xml.Linq;

namespace LanTrans {
    internal static class AttachmentState {
        internal static void MergeFiles(XElement previous, XElement updated) {
            var previousFiles = previous.Element("files");
            if (previousFiles != null && string.IsNullOrEmpty((string)updated.Element("files")))
                updated.SetElementValue("files", previousFiles.Value);
            var previousAttachments = previous.Element("attachments");
            var updatedAttachments = updated.Element("attachments");
            if (previousAttachments != null && previousAttachments.HasElements
                && (updatedAttachments == null || !updatedAttachments.HasElements)
                && (string)previous.Element("files") == (string)updated.Element("files")) {
                if (updatedAttachments != null) updatedAttachments.Remove();
                updated.Add(new XElement(previousAttachments));
            }
        }
        internal static bool IsImageName(string name) {
            string extension = Path.GetExtension(name ?? "").ToLowerInvariant();
            return new[] { ".png", ".jpg", ".jpeg", ".gif", ".bmp", ".tif", ".tiff", ".webp", ".heic", ".heif", ".avif", ".svg", ".ico" }.Contains(extension);
        }
        internal static string IconKind(XElement message, int index, string name) {
            var metadata = message.Element("attachments");
            var item = metadata == null ? null : metadata.Elements("attachment").ElementAtOrDefault(index);
            if (item != null && String.Equals((string)item.Attribute("name"), name, StringComparison.Ordinal)) {
                if ((string)item.Attribute("type") == "folder") return "folder";
                if ((string)item.Attribute("type") == "file") return IsImageName(name) ? "image" : "file";
            }
            // Older received history has no offer metadata. Its saved top-level
            // target can still establish the type without guessing by extension.
            string directory = (string)message.Attribute("directory");
            if ((string)message.Attribute("direction") == "in" && (string)message.Attribute("transfer") == "complete"
                && !String.IsNullOrEmpty(directory) && !String.IsNullOrEmpty(name)
                && name != "." && name != ".." && name.IndexOfAny(Path.GetInvalidFileNameChars()) < 0) {
                try {
                    string target = Path.Combine(directory, name);
                    if (Directory.Exists(target)) return "folder";
                } catch (ArgumentException) { } catch (NotSupportedException) { } catch (IOException) { } catch (System.Security.SecurityException) { }
            }
            // No extension does not imply a directory (e.g. README).
            return IsImageName(name) ? "image" : "file";
        }
    }
}
