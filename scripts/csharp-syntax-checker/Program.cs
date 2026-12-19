using System.Text.Json;
using Microsoft.CodeAnalysis;
using Microsoft.CodeAnalysis.CSharp;

static int CheckAsmdefFiles(string rootDir)
{
    int asmdefCount = 0;
    int errors = 0;

    foreach (string path in Directory.EnumerateFiles(rootDir, "*.asmdef", SearchOption.AllDirectories).OrderBy(p => p, StringComparer.Ordinal))
    {
        asmdefCount++;
        try
        {
            using JsonDocument doc = JsonDocument.Parse(File.ReadAllText(path));
            if (!doc.RootElement.TryGetProperty("name", out JsonElement nameEl) || string.IsNullOrWhiteSpace(nameEl.GetString()))
            {
                Console.Error.WriteLine($"ERROR: .asmdef missing non-empty 'name': {path}");
                errors++;
            }
        }
        catch (Exception ex)
        {
            Console.Error.WriteLine($"ERROR: Invalid JSON in .asmdef {path}: {ex.Message}");
            errors++;
        }
    }

    return errors == 0 ? asmdefCount : -errors;
}

string[] targets = args.Length > 0 ? args : new[] { Path.Combine("unity", "Assets") };
var csFiles = new SortedSet<string>(StringComparer.Ordinal);
int asmdefTotal = 0;
int failureCount = 0;

foreach (string target in targets)
{
    string full = Path.GetFullPath(target);
    if (File.Exists(full))
    {
        if (full.EndsWith(".cs", StringComparison.OrdinalIgnoreCase))
        {
            csFiles.Add(full);
        }
    }
    else if (Directory.Exists(full))
    {
        int asmResult = CheckAsmdefFiles(full);
        if (asmResult < 0)
        {
            failureCount += -asmResult;
        }
        else
        {
            asmdefTotal += asmResult;
        }

        foreach (string cs in Directory.EnumerateFiles(full, "*.cs", SearchOption.AllDirectories))
        {
            csFiles.Add(cs);
        }
    }
    else
    {
        Console.Error.WriteLine($"ERROR: Target path does not exist: {target}");
        return 2;
    }
}

if (csFiles.Count == 0)
{
    Console.Error.WriteLine("ERROR: No .cs files found to parse.");
    return 2;
}

var playerOptions = CSharpParseOptions.Default
    .WithLanguageVersion(LanguageVersion.CSharp9)
    .WithPreprocessorSymbols(
        "UNITY_2020_1_OR_NEWER",
        "UNITY_6000_0_OR_NEWER",
        "UNITY_IOS"
    );

var editorOptions = CSharpParseOptions.Default
    .WithLanguageVersion(LanguageVersion.CSharp9)
    .WithPreprocessorSymbols(
        "UNITY_EDITOR",
        "UNITY_EDITOR_LINUX",
        "UNITY_2020_1_OR_NEWER",
        "UNITY_6000_0_OR_NEWER"
    );

foreach (string filePath in csFiles)
{
    string text = File.ReadAllText(filePath);
    foreach ((string mode, CSharpParseOptions opts) in new[] { ("player", playerOptions), ("editor", editorOptions) })
    {
        SyntaxTree tree = CSharpSyntaxTree.ParseText(text, opts, filePath);
        foreach (Diagnostic diag in tree.GetDiagnostics())
        {
            if (diag.Severity == DiagnosticSeverity.Error)
            {
                FileLinePositionSpan span = diag.Location.GetLineSpan();
                int line = span.StartLinePosition.Line + 1;
                int col = span.StartLinePosition.Character + 1;
                Console.Error.WriteLine($"{filePath}({line},{col}): error {diag.Id} [{mode}]: {diag.GetMessage()}");
                failureCount++;
            }
        }
    }
}

Console.WriteLine($"[CSharpSyntaxChecker] Parsed {csFiles.Count} C# files across {asmdefTotal} .asmdef manifests (player + editor defines): {failureCount} syntax/manifest errors.");
return failureCount == 0 ? 0 : 1;
