using System;
using System.Text.RegularExpressions;
using System.Windows;
using System.Windows.Controls;
using System.Windows.Documents;
using System.Windows.Media;

namespace LanTrans {
    internal sealed class CompactMessageText : RichTextBox {
        internal string Body;
        protected override Size MeasureOverride(Size availableSize) {
            var text = new FormattedText(Body, System.Globalization.CultureInfo.CurrentUICulture, FlowDirection,
                new Typeface(Document.FontFamily, Document.FontStyle, Document.FontWeight, Document.FontStretch), Document.FontSize, Brushes.Black, VisualTreeHelper.GetDpi(this).PixelsPerDip);
            double width = Math.Ceiling(text.WidthIncludingTrailingWhitespace) + 24;
            return base.MeasureOverride(new Size(Math.Min(availableSize.Width, Math.Max(8, width)), availableSize.Height));
        }
    }
    internal static class MessageText {
        private static readonly Regex WebAddress = new Regex(@"https?://[^\s<>""'，。！？；、]+", RegexOptions.IgnoreCase | RegexOptions.CultureInvariant);
        public static bool TryWebAddress(string value, out Uri address) {
            return Uri.TryCreate(value, UriKind.Absolute, out address) &&
                (address.Scheme == Uri.UriSchemeHttp || address.Scheme == Uri.UriSchemeHttps) && !String.IsNullOrEmpty(address.Host);
        }
        public static RichTextBox Create(string body, Action<Uri> navigate) {
            var paragraph = new Paragraph { Margin = new Thickness(0) };
            int offset = 0;
            foreach (Match match in WebAddress.Matches(body)) {
                string value = match.Value.TrimEnd('.', ',', ';', '!', '?', ')', ']', '}', '）', '：');
                Uri address;
                if (!TryWebAddress(value, out address)) continue;
                paragraph.Inlines.Add(new Run(body.Substring(offset, match.Index - offset)));
                var link = new Hyperlink(new Run(value)) { NavigateUri = address, ToolTip = address.AbsoluteUri, Foreground = Contact.Paint("#137568") };
                link.RequestNavigate += (sender, args) => {
                    Uri safeAddress;
                    if (TryWebAddress(args.Uri.AbsoluteUri, out safeAddress)) navigate(safeAddress);
                    args.Handled = true;
                };
                paragraph.Inlines.Add(link);
                offset = match.Index + value.Length;
            }
            paragraph.Inlines.Add(new Run(body.Substring(offset)));
            return new CompactMessageText { Body = body,
                Document = new FlowDocument(paragraph) { PagePadding = new Thickness(0), FontFamily = new FontFamily("Microsoft YaHei UI, Segoe UI"), FontSize = 16, Foreground = Contact.Paint("#27423E") },
                IsReadOnly = true, IsDocumentEnabled = true, BorderThickness = new Thickness(0), Background = Brushes.Transparent,
                Padding = new Thickness(0), MaxHeight = 400, VerticalScrollBarVisibility = ScrollBarVisibility.Auto, HorizontalScrollBarVisibility = ScrollBarVisibility.Disabled
            };
        }
    }
}
