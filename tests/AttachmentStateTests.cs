using System;
using System.Xml.Linq;
using LanTrans;

internal static class AttachmentStateTests {
    private static int failures;
    private static int cases;

    private static void Check(string name, string previousXml, string updatedXml, string expectedXml) {
        cases++;
        try {
            var previous = XElement.Parse(previousXml);
            var updated = XElement.Parse(updatedXml);
            var history = new XElement("history", previous);
            var snapshot = new XElement("snapshot", updated);
            var originalHistory = new XElement(history);
            var originalFiles = previous.Element("files");

            AttachmentState.MergeFiles(previous, updated);

            if (!XNode.DeepEquals(updated, XElement.Parse(expectedXml)))
                throw new Exception("merged message differs from expected XML");
            if (!XNode.DeepEquals(history, originalHistory) || previous.Parent != history)
                throw new Exception("previous message or its parent changed");
            if (updated.Parent != snapshot)
                throw new Exception("updated message was moved");
            if (originalFiles != null && (originalFiles.Parent != previous || previous.Element("files") != originalFiles))
                throw new Exception("previous files node was moved or replaced");
            if (originalFiles != null && Object.ReferenceEquals(originalFiles, updated.Element("files")))
                throw new Exception("files node is shared with previous message");
            Console.WriteLine("PASS " + name);
        } catch (Exception error) {
            failures++;
            Console.WriteLine("FAIL " + name + ": " + error.GetType().Name + " - " + error.Message);
        }
    }

    private static int Main() {
        const string previous = "<message id='old' transfer='waiting'><body>old body</body><files marker='keep'>中文.json\nsecond.bin</files><extra value='old'/></message>";
        Check("missing update files retains old names and other fields", previous,
            "<message id='new' transfer='complete'><body>new body</body><extra value='new'/></message>",
            "<message id='new' transfer='complete'><body>new body</body><extra value='new'/><files>中文.json\nsecond.bin</files></message>");
        Check("empty update files retains names and existing node attributes", previous,
            "<message id='new' transfer='error'><files marker='new'/><body>new body</body></message>",
            "<message id='new' transfer='error'><files marker='new'>中文.json\nsecond.bin</files><body>new body</body></message>");
        Check("nonempty update files wins", previous,
            "<message id='new'><files>replacement.json</files><body>new body</body></message>",
            "<message id='new'><files>replacement.json</files><body>new body</body></message>");
        Check("old files absent leaves new list unchanged", "<message><body>old body</body></message>",
            "<message id='new'><files>replacement.json</files><body>new body</body></message>",
            "<message id='new'><files>replacement.json</files><body>new body</body></message>");
        Check("both files absent remains absent", "<message><body>old body</body></message>",
            "<message transfer='complete'><body>new body</body></message>",
            "<message transfer='complete'><body>new body</body></message>");
        Check("old files absent leaves empty update node unchanged", "<message/>",
            "<message><files marker='new'/><extra/></message>",
            "<message><files marker='new'/><extra/></message>");
        Check("empty old list remains empty when update node is missing", "<message><files/></message>",
            "<message><body>new body</body></message>",
            // SetElementValue creates an explicit empty value; DeepEquals distinguishes its node form.
            "<message><body>new body</body><files></files></message>");
        Check("whitespace update remains nonempty", previous,
            "<message><files xml:space='preserve'> </files><body>new body</body></message>",
            "<message><files xml:space='preserve'> </files><body>new body</body></message>");
        Console.WriteLine("AttachmentState: " + (cases - failures) + "/" + cases + " passed");
        return failures == 0 ? 0 : 1;
    }
}
