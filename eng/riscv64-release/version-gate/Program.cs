using System.Formats.Tar;
using System.IO.Compression;
using System.Reflection.Metadata;
using System.Reflection.PortableExecutable;

if (args.Length == 0)
{
    Console.Error.WriteLine("Usage: ReleaseVersionGate <artifact-or-directory> [...]");
    return 2;
}

var scanner = new Scanner();
foreach (string input in args)
    scanner.ScanInput(input);

Console.WriteLine($"Managed images: {scanner.Images}; forbidden versions: {scanner.Findings}; errors: {scanner.Errors}");
if (scanner.Images == 0)
{
    Console.Error.WriteLine("ERROR: no managed assemblies were inspected");
    return 2;
}
return scanner.Errors != 0 ? 2 : scanner.Findings != 0 ? 1 : 0;

sealed class Scanner
{
    private static readonly Version ForbiddenVersion = new(42, 42, 42, 42);
    private const int MaxNesting = 8;
    public int Images { get; private set; }
    public int Findings { get; private set; }
    public int Errors { get; private set; }

    public void ScanInput(string path)
    {
        try
        {
            if (Directory.Exists(path))
            {
                ScanDirectory(path);
            }
            else
            {
                ScanFile(path, explicitInput: true);
            }
        }
        catch (Exception e)
        {
            Error(path, e);
        }
    }

    private void ScanDirectory(string directory)
    {
        foreach (string path in Directory.EnumerateFileSystemEntries(directory))
        {
            var attributes = File.GetAttributes(path);
            if ((attributes & FileAttributes.ReparsePoint) != 0)
                Error(path, new InvalidDataException("symbolic links are not inspected"));
            else if ((attributes & FileAttributes.Directory) != 0)
                ScanDirectory(path);
            else
                ScanFile(path, explicitInput: false);
        }
    }

    private void ScanFile(string path, bool explicitInput)
    {
        if (!IsSupported(path))
        {
            if (explicitInput) Error(path, new InvalidDataException("unsupported artifact type"));
            return;
        }
        using var stream = File.OpenRead(path);
        ScanStream(stream, path, path, 0);
    }

    private void ScanStream(Stream stream, string name, string location, int depth)
    {
        if (depth > MaxNesting)
            throw new InvalidDataException($"archive nesting exceeds {MaxNesting}: {location}");

        if (IsManagedCandidate(name))
        {
            using var image = CopyToSeekable(stream);
            InspectAssembly(image, location);
        }
        else if (HasSuffix(name, ".nupkg") || HasSuffix(name, ".zip"))
        {
            using var image = CopyToSeekable(stream);
            using var zip = new ZipArchive(image, ZipArchiveMode.Read);
            foreach (var entry in zip.Entries.Where(e => IsSupported(e.FullName)))
            {
                using var item = entry.Open();
                ScanStream(item, entry.FullName, $"{location}!{entry.FullName}", depth + 1);
            }
        }
        else if (HasSuffix(name, ".tar.gz") || HasSuffix(name, ".tgz"))
        {
            using var gzip = new GZipStream(stream, CompressionMode.Decompress, leaveOpen: true);
            ScanTar(gzip, location, depth);
        }
        else if (HasSuffix(name, ".tar"))
        {
            ScanTar(stream, location, depth);
        }
    }

    private void ScanTar(Stream stream, string location, int depth)
    {
        using var tar = new TarReader(stream, leaveOpen: true);
        var inspected = new HashSet<string>(StringComparer.Ordinal);
        var links = new Dictionary<string, string>(StringComparer.Ordinal);
        while (tar.GetNextEntry() is { } entry)
        {
            if (!IsSupported(entry.Name)) continue;
            string path = NormalizeArchivePath(entry.Name);
            if (entry.DataStream is not null)
            {
                ScanStream(entry.DataStream, entry.Name, $"{location}!{entry.Name}", depth + 1);
                inspected.Add(path);
            }
            else if (entry.EntryType is TarEntryType.SymbolicLink or TarEntryType.HardLink)
            {
                string parent = entry.EntryType == TarEntryType.SymbolicLink && path.Contains('/')
                    ? path[..path.LastIndexOf('/')] + "/" : "";
                if (entry.LinkName.StartsWith('/') || entry.LinkName.Contains('\\'))
                    throw new InvalidDataException($"unsafe archive link: {entry.Name}");
                links.Add(path, NormalizeArchivePath(parent + entry.LinkName));
            }
            else if (entry.EntryType is not TarEntryType.Directory)
                Error($"{location}!{entry.Name}", new InvalidDataException("archive entry has no content"));
        }

        // A link is acceptable only if its eventual in-archive target was actually scanned.
        foreach (var link in links)
        {
            var visited = new HashSet<string>(StringComparer.Ordinal) { link.Key };
            string target = link.Value;
            while (links.TryGetValue(target, out string? next) && visited.Add(target))
                target = next;
            if (!inspected.Contains(target))
                Error($"{location}!{link.Key}", new InvalidDataException($"uninspected link target: {link.Value}"));
        }
    }

    private static string NormalizeArchivePath(string path)
    {
        if (path.StartsWith('/') || path.Contains('\\'))
            throw new InvalidDataException($"unsafe archive path: {path}");
        var parts = new List<string>();
        foreach (string part in path.Split('/'))
        {
            if (part is "" or ".") continue;
            if (part == "..")
            {
                if (parts.Count == 0) throw new InvalidDataException($"archive path escapes root: {path}");
                parts.RemoveAt(parts.Count - 1);
            }
            else parts.Add(part);
        }
        return string.Join('/', parts);
    }

    private void InspectAssembly(MemoryStream image, string location)
    {
        // Native ELF and Mach-O files are not managed PE images; unknown formats fail closed.
        byte[] bytes = image.GetBuffer();
        bool looksLikePe = image.Length >= 2 && bytes[0] == 'M' && bytes[1] == 'Z';
        if (!looksLikePe)
        {
            bool elf = image.Length >= 4 && bytes[0] == 0x7f && bytes[1] == 'E' && bytes[2] == 'L' && bytes[3] == 'F';
            bool machO = image.Length >= 4 && ((bytes[0] == 0xcf && bytes[1] == 0xfa && bytes[2] == 0xed && bytes[3] == 0xfe) ||
                (bytes[0] == 0xfe && bytes[1] == 0xed && bytes[2] == 0xfa && (bytes[3] == 0xce || bytes[3] == 0xcf)) ||
                (bytes[0] == 0xce && bytes[1] == 0xfa && bytes[2] == 0xed && bytes[3] == 0xfe));
            if (!elf && !machO) Error(location, new InvalidDataException("unknown assembly format"));
            return;
        }
        try
        {
            using var pe = new PEReader(image);
            if (!pe.HasMetadata) return;
            var metadata = pe.GetMetadataReader();
            if (!metadata.IsAssembly) return;
            Images++;
            var definition = metadata.GetAssemblyDefinition();
            if (definition.Version == ForbiddenVersion)
                Finding(location, "assembly", metadata.GetString(definition.Name), definition.Version);
            foreach (var handle in metadata.AssemblyReferences)
            {
                var reference = metadata.GetAssemblyReference(handle);
                if (reference.Version == ForbiddenVersion)
                    Finding(location, "reference", metadata.GetString(reference.Name), reference.Version);
            }
        }
        catch (BadImageFormatException e)
        {
            Error(location, e);
        }
    }

    private static MemoryStream CopyToSeekable(Stream input)
    {
        var buffer = new MemoryStream();
        input.CopyTo(buffer);
        buffer.Position = 0;
        return buffer;
    }

    private void Finding(string location, string kind, string name, Version version)
    {
        Findings++;
        Console.WriteLine($"REJECT {location} | {kind} {name} {version}");
    }

    private void Error(string location, Exception error)
    {
        Errors++;
        Console.Error.WriteLine($"ERROR {location}: {error.Message}");
    }

    private static bool IsManagedCandidate(string name) => HasSuffix(name, ".dll") || HasSuffix(name, ".exe");
    private static bool IsSupported(string name) => IsManagedCandidate(name) || HasSuffix(name, ".nupkg") ||
        HasSuffix(name, ".zip") || HasSuffix(name, ".tar.gz") || HasSuffix(name, ".tgz") || HasSuffix(name, ".tar");
    private static bool HasSuffix(string name, string suffix) => name.EndsWith(suffix, StringComparison.OrdinalIgnoreCase);
}
