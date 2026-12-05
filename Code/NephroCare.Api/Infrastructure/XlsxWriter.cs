using System.Globalization;
using System.IO.Compression;
using System.Security;
using System.Text;

namespace NephroCare.Api.Infrastructure;

/// <summary>
/// Writes a real Excel workbook (.xlsx, Office Open XML) with no third-party package: one right-to-left sheet with a
/// title, the period, a bold header row with filters, frozen panes, real numbers and dates (Excel can sum and sort
/// them), and Arabic text that opens correctly in any Excel version, unlike CSV.
/// </summary>
public static class XlsxWriter
{
    public sealed record Column(string Key, string Header);

    // Style indexes in styles.xml (cellXfs).
    private const int StyleTitle = 1, StyleSubtitle = 2, StyleHeader = 3, StyleText = 4, StyleNumber = 5, StyleDate = 6, StyleDateTime = 7, StyleDecimal = 8;
    private const int HeaderRow = 4;

    public static byte[] Build(string sheetTitle, string subtitle, IReadOnlyList<Column> columns, IReadOnlyList<IReadOnlyDictionary<string, object?>> rows)
    {
        using var stream = new MemoryStream();
        using (var zip = new ZipArchive(stream, ZipArchiveMode.Create, leaveOpen: true))
        {
            Add(zip, "[Content_Types].xml", ContentTypes);
            Add(zip, "_rels/.rels", RootRels);
            Add(zip, "xl/_rels/workbook.xml.rels", WorkbookRels);
            Add(zip, "xl/styles.xml", Styles);
            var lastCol = ColumnName(Math.Max(columns.Count, 1));
            var lastRow = HeaderRow + Math.Max(rows.Count, 1);
            Add(zip, "xl/workbook.xml", Workbook(columns.Count > 0 ? $"'التقرير'!$A${HeaderRow}:${lastCol}${lastRow}" : null));
            Add(zip, "xl/worksheets/sheet1.xml", Sheet(sheetTitle, subtitle, columns, rows, lastCol, lastRow));
        }
        return stream.ToArray();
    }

    private static string Sheet(string title, string subtitle, IReadOnlyList<Column> columns, IReadOnlyList<IReadOnlyDictionary<string, object?>> rows, string lastCol, int lastRow)
    {
        var sb = new StringBuilder();
        sb.Append("""<?xml version="1.0" encoding="UTF-8" standalone="yes"?>""");
        sb.Append("""<worksheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships">""");
        sb.Append($"""<sheetViews><sheetView rightToLeft="1" workbookViewId="0"><pane ySplit="{HeaderRow}" topLeftCell="A{HeaderRow + 1}" activePane="bottomLeft" state="frozen"/></sheetView></sheetViews>""");
        sb.Append("""<sheetFormatPr defaultRowHeight="18"/>""");

        // Column widths from the longest value (Arabic letters are about as wide as Latin ones in Calibri).
        if (columns.Count > 0)
        {
            sb.Append("<cols>");
            for (var c = 0; c < columns.Count; c++)
            {
                var longest = Math.Max(columns[c].Header.Length, rows.Take(500).Select(r => Display(r.GetValueOrDefault(columns[c].Key)).Length).DefaultIfEmpty(0).Max());
                var width = Math.Clamp(longest + 3, 8, 60);
                sb.Append($"""<col min="{c + 1}" max="{c + 1}" width="{width}" customWidth="1"/>""");
            }
            sb.Append("</cols>");
        }

        sb.Append("<sheetData>");
        sb.Append($"""<row r="1" ht="26" customHeight="1">{InlineCell("A1", title, StyleTitle)}</row>""");
        sb.Append($"""<row r="2">{InlineCell("A2", subtitle, StyleSubtitle)}</row>""");
        sb.Append($"""<row r="{HeaderRow}" ht="22" customHeight="1">""");
        for (var c = 0; c < columns.Count; c++) sb.Append(InlineCell($"{ColumnName(c + 1)}{HeaderRow}", columns[c].Header, StyleHeader));
        if (columns.Count == 0) sb.Append(InlineCell($"A{HeaderRow}", "البيان", StyleHeader));
        sb.Append("</row>");

        if (rows.Count == 0)
            sb.Append($"""<row r="{HeaderRow + 1}">{InlineCell($"A{HeaderRow + 1}", "لا توجد بيانات في هذه الفترة", StyleText)}</row>""");

        for (var i = 0; i < rows.Count; i++)
        {
            var r = HeaderRow + 1 + i;
            sb.Append($"""<row r="{r}">""");
            for (var c = 0; c < columns.Count; c++)
                sb.Append(ValueCell($"{ColumnName(c + 1)}{r}", rows[i].GetValueOrDefault(columns[c].Key)));
            sb.Append("</row>");
        }
        sb.Append("</sheetData>");

        if (columns.Count > 0) sb.Append($"""<autoFilter ref="A{HeaderRow}:{lastCol}{lastRow}"/>""");
        if (columns.Count > 1) sb.Append($"""<mergeCells count="2"><mergeCell ref="A1:{lastCol}1"/><mergeCell ref="A2:{lastCol}2"/></mergeCells>""");
        sb.Append("""<pageMargins left="0.4" right="0.4" top="0.5" bottom="0.5" header="0.3" footer="0.3"/>""");
        sb.Append("""<pageSetup orientation="landscape" fitToWidth="1" fitToHeight="0"/>""");
        sb.Append("</worksheet>");
        return sb.ToString();
    }

    private static string ValueCell(string reference, object? value)
    {
        switch (value)
        {
            case null or DBNull:
                return "";
            case bool b:
                return InlineCell(reference, b ? "نعم" : "لا", StyleText);
            case byte or short or int or long:
                return $"""<c r="{reference}" s="{StyleNumber}"><v>{Convert.ToInt64(value).ToString(CultureInfo.InvariantCulture)}</v></c>""";
            case decimal or double or float:
                var number = Convert.ToDouble(value, CultureInfo.InvariantCulture);
                return double.IsFinite(number)
                    ? $"""<c r="{reference}" s="{StyleDecimal}"><v>{number.ToString("R", CultureInfo.InvariantCulture)}</v></c>"""
                    : "";
            case DateTime dt:
                return DateCell(reference, dt, dt.TimeOfDay == TimeSpan.Zero ? StyleDate : StyleDateTime);
            case DateTimeOffset dto:
                return DateCell(reference, dto.LocalDateTime, StyleDateTime);
            case DateOnly d:
                return DateCell(reference, d.ToDateTime(TimeOnly.MinValue), StyleDate);
            case TimeSpan ts:
                return InlineCell(reference, ts.ToString(@"hh\:mm"), StyleText);
            default:
                return InlineCell(reference, Convert.ToString(ReportLabels.Value(value), CultureInfo.InvariantCulture) ?? "", StyleText);
        }
    }

    private static string DateCell(string reference, DateTime value, int style)
    {
        if (value.Year < 1900) return "";
        return $"""<c r="{reference}" s="{style}"><v>{value.ToOADate().ToString("R", CultureInfo.InvariantCulture)}</v></c>""";
    }

    private static string InlineCell(string reference, string text, int style) =>
        $"""<c r="{reference}" s="{style}" t="inlineStr"><is><t xml:space="preserve">{Escape(text)}</t></is></c>""";

    private static string Display(object? value) => value switch
    {
        null or DBNull => "",
        DateTime dt => dt.TimeOfDay == TimeSpan.Zero ? "0000-00-00" : "0000-00-00 00:00",
        _ => Convert.ToString(ReportLabels.Value(value), CultureInfo.InvariantCulture) ?? ""
    };

    // Excel cells hold at most 32,767 characters, and XML 1.0 forbids most control characters.
    private static string Escape(string text)
    {
        if (text.Length > 32000) text = text[..32000];
        var clean = new StringBuilder(text.Length);
        foreach (var ch in text)
            if (ch is '\t' or '\n' or '\r' || ch >= ' ') clean.Append(ch);
        return SecurityElement.Escape(clean.ToString()) ?? "";
    }

    private static string ColumnName(int index)
    {
        var name = "";
        while (index > 0)
        {
            var rem = (index - 1) % 26;
            name = (char)('A' + rem) + name;
            index = (index - 1) / 26;
        }
        return name;
    }

    private static void Add(ZipArchive zip, string path, string content)
    {
        var entry = zip.CreateEntry(path, CompressionLevel.Optimal);
        using var writer = new StreamWriter(entry.Open(), new UTF8Encoding(false));
        writer.Write(content);
    }

    private static string Workbook(string? filterRange) =>
        $"""<?xml version="1.0" encoding="UTF-8" standalone="yes"?><workbook xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main" xmlns:r="http://schemas.openxmlformats.org/officeDocument/2006/relationships"><bookViews><workbookView/></bookViews><sheets><sheet name="التقرير" sheetId="1" r:id="rId1"/></sheets>{(filterRange is null ? "" : $"""<definedNames><definedName name="_xlnm._FilterDatabase" localSheetId="0" hidden="1">{Escape(filterRange)}</definedName></definedNames>""")}</workbook>""";

    private const string ContentTypes = """<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Types xmlns="http://schemas.openxmlformats.org/package/2006/content-types"><Default Extension="rels" ContentType="application/vnd.openxmlformats-package.relationships+xml"/><Default Extension="xml" ContentType="application/xml"/><Override PartName="/xl/workbook.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.sheet.main+xml"/><Override PartName="/xl/worksheets/sheet1.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.worksheet+xml"/><Override PartName="/xl/styles.xml" ContentType="application/vnd.openxmlformats-officedocument.spreadsheetml.styles+xml"/></Types>""";

    private const string RootRels = """<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/officeDocument" Target="xl/workbook.xml"/></Relationships>""";

    private const string WorkbookRels = """<?xml version="1.0" encoding="UTF-8" standalone="yes"?><Relationships xmlns="http://schemas.openxmlformats.org/package/2006/relationships"><Relationship Id="rId1" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/worksheet" Target="worksheets/sheet1.xml"/><Relationship Id="rId2" Type="http://schemas.openxmlformats.org/officeDocument/2006/relationships/styles" Target="styles.xml"/></Relationships>""";

    // 0 default · 1 title · 2 subtitle · 3 header · 4 text · 5 integer · 6 date · 7 date+time · 8 decimal
    private const string Styles = """<?xml version="1.0" encoding="UTF-8" standalone="yes"?><styleSheet xmlns="http://schemas.openxmlformats.org/spreadsheetml/2006/main"><numFmts count="3"><numFmt numFmtId="164" formatCode="yyyy-mm-dd"/><numFmt numFmtId="165" formatCode="yyyy-mm-dd hh:mm"/><numFmt numFmtId="166" formatCode="#,##0.00"/></numFmts><fonts count="4"><font><sz val="11"/><name val="Calibri"/><family val="2"/></font><font><b/><sz val="15"/><color rgb="FF075985"/><name val="Calibri"/><family val="2"/></font><font><sz val="10"/><color rgb="FF475569"/><name val="Calibri"/><family val="2"/></font><font><b/><sz val="11"/><color rgb="FF075985"/><name val="Calibri"/><family val="2"/></font></fonts><fills count="3"><fill><patternFill patternType="none"/></fill><fill><patternFill patternType="gray125"/></fill><fill><patternFill patternType="solid"><fgColor rgb="FFE0F2FE"/><bgColor indexed="64"/></patternFill></fill></fills><borders count="2"><border><left/><right/><top/><bottom/><diagonal/></border><border><left style="thin"><color rgb="FFCBD5E1"/></left><right style="thin"><color rgb="FFCBD5E1"/></right><top style="thin"><color rgb="FFCBD5E1"/></top><bottom style="thin"><color rgb="FFCBD5E1"/></bottom><diagonal/></border></borders><cellStyleXfs count="1"><xf numFmtId="0" fontId="0" fillId="0" borderId="0"/></cellStyleXfs><cellXfs count="9"><xf numFmtId="0" fontId="0" fillId="0" borderId="0" xfId="0"/><xf numFmtId="0" fontId="1" fillId="0" borderId="0" xfId="0" applyFont="1"/><xf numFmtId="0" fontId="2" fillId="0" borderId="0" xfId="0" applyFont="1"/><xf numFmtId="0" fontId="3" fillId="2" borderId="1" xfId="0" applyFont="1" applyFill="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center" vertical="center" wrapText="1"/></xf><xf numFmtId="0" fontId="0" fillId="0" borderId="1" xfId="0" applyBorder="1" applyAlignment="1"><alignment vertical="top" wrapText="1"/></xf><xf numFmtId="1" fontId="0" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyBorder="1"/><xf numFmtId="164" fontId="0" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center"/></xf><xf numFmtId="165" fontId="0" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyBorder="1" applyAlignment="1"><alignment horizontal="center"/></xf><xf numFmtId="166" fontId="0" fillId="0" borderId="1" xfId="0" applyNumberFormat="1" applyBorder="1"/></cellXfs><cellStyles count="1"><cellStyle name="Normal" xfId="0" builtinId="0"/></cellStyles></styleSheet>""";
}
