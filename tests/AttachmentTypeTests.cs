using System;
using System.IO;
using System.Xml.Linq;
using LanTrans;

internal static class AttachmentTypeTests {
    private static void Assert(bool value, string message) { if (!value) throw new Exception(message); }
    private static int Main() {
        var message = XElement.Parse("<message><files>README\nphoto.PNG\nfolder.png\nnotes.pdf</files><attachments><attachment name='README' type='file'/><attachment name='photo.PNG' type='file'/><attachment name='folder.png' type='folder'/><attachment name='notes.pdf' type='file'/></attachments></message>");
        var names = message.Element("files").Value.Split('\n');
        var expected = new[] { "file", "image", "folder", "file" };
        for (int i = 0; i < names.Length; i++) Assert(AttachmentState.IconKind(message, i, names[i]) == expected[i], "Wrong mixed attachment type: " + names[i]);
        var completed = XElement.Parse("<message transfer='complete'><files/></message>");
        AttachmentState.MergeFiles(message, completed);
        var reopened = XElement.Parse(completed.ToString());
        Assert(AttachmentState.IconKind(reopened, 2, "folder.png") == "folder", "Directory type was lost after completion/history reload.");
        Assert(!Object.ReferenceEquals(message.Element("attachments"), completed.Element("attachments")), "Metadata node was moved/shared.");
        var renamed = XElement.Parse("<message><files>renamed.bin</files></message>");
        AttachmentState.MergeFiles(message, renamed);
        Assert(renamed.Element("attachments") == null, "Stale type metadata copied to different filenames.");
        var newMetadata = XElement.Parse("<message><files>folder.png</files><attachments><attachment name='folder.png' type='file'/></attachments></message>");
        AttachmentState.MergeFiles(message, newMetadata);
        Assert(AttachmentState.IconKind(newMetadata, 0, "folder.png") == "image", "Fresh type metadata must win.");
        var legacy = XElement.Parse("<message/>");
        Assert(AttachmentState.IconKind(legacy, 0, "README") == "file", "Extensionless files must not be guessed as folders.");
        Assert(AttachmentState.IconKind(legacy, 0, "image.WeBp") == "image", "Image extensions must be case insensitive.");
        Assert(AttachmentState.IconKind(message, 2, "different.png") == "image", "Mismatched name must not inherit folder metadata.");
        string root = Path.Combine(Path.GetTempPath(), "LanTrans-old-types-" + Guid.NewGuid().ToString("N"));
        Directory.CreateDirectory(root);
        try {
            Directory.CreateDirectory(Path.Combine(root, "Folder-A"));
            Directory.CreateDirectory(Path.Combine(root, "folder.png"));
            File.WriteAllText(Path.Combine(root, "README"), "fixture");
            var old = new XElement("message", new XAttribute("direction", "in"), new XAttribute("transfer", "complete"), new XAttribute("directory", root));
            Assert(AttachmentState.IconKind(old, 0, "Folder-A") == "folder", "Legacy received directory must use saved target type.");
            Assert(AttachmentState.IconKind(old, 0, "folder.png") == "folder", "Legacy directory with image extension must remain a folder.");
            Assert(AttachmentState.IconKind(old, 0, "README") == "file", "Legacy saved file must remain a file.");
            Assert(AttachmentState.IconKind(old, 0, "missing") == "file", "Missing legacy target must not be guessed as a directory.");
            old.SetAttributeValue("transfer", "offered");
            Assert(AttachmentState.IconKind(old, 0, "Folder-A") == "file", "Pending offers must not use unrelated saved targets.");
            old.SetAttributeValue("transfer", "complete"); old.SetAttributeValue("direction", "out");
            Assert(AttachmentState.IconKind(old, 0, "Folder-A") == "file", "Outgoing history must not use a receive directory.");
        } finally { Directory.Delete(root, true); }
        Console.WriteLine("PASS mixed file/image/folder classification, folder named .png, history persistence, fresh metadata and legacy fallback");
        return 0;
    }
}
