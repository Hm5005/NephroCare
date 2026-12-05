namespace NephroCare.Api.Infrastructure;

/// <summary>
/// Safe building of archive folders and file names from user-supplied values.
/// Every path written to disk must stay inside the configured archive root.
/// </summary>
public static class ArchivePaths
{
    public const long MaxUploadBytes = 25L * 1024 * 1024;

    public static readonly HashSet<string> AllowedExtensions = new(StringComparer.OrdinalIgnoreCase)
    {
        ".pdf", ".png", ".jpg", ".jpeg", ".bmp", ".tif", ".tiff", ".doc", ".docx", ".xls", ".xlsx", ".txt", ".dcm"
    };

    /// <summary>Turns a user value into a single safe folder/file name segment (no separators, no "..").</summary>
    public static string SafePart(string? value, string fallback)
    {
        var invalid = Path.GetInvalidFileNameChars();
        var cleaned = string.Concat((value ?? string.Empty).Select(ch => invalid.Contains(ch) || ch == '/' || ch == '\\' ? '_' : ch)).Trim();
        cleaned = cleaned.Trim('.', ' ');
        if (cleaned.Length > 80) cleaned = cleaned[..80];
        return string.IsNullOrWhiteSpace(cleaned) ? fallback : cleaned;
    }

    /// <summary>Returns the normalized extension if allowed, otherwise null.</summary>
    public static string? AllowedExtension(string? fileName)
    {
        var extension = Path.GetExtension(fileName ?? string.Empty).ToLowerInvariant();
        return !string.IsNullOrWhiteSpace(extension) && AllowedExtensions.Contains(extension) ? extension : null;
    }

    /// <summary>Combines the parts under the root and throws if the result escapes the root.</summary>
    public static string Under(string root, params string[] parts)
    {
        var fullRoot = Path.GetFullPath(root).TrimEnd(Path.DirectorySeparatorChar) + Path.DirectorySeparatorChar;
        var combined = Path.GetFullPath(Path.Combine(new[] { fullRoot }.Concat(parts).ToArray()));
        if (!combined.StartsWith(fullRoot, StringComparison.OrdinalIgnoreCase))
            throw new InvalidOperationException("مسار الملف خارج مجلد الأرشيف المسموح.");
        return combined;
    }
}
