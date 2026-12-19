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

static int RunSemanticTypeCheck(string assetsDir, CSharpParseOptions playerOptions)
{
    string repoRoot = Path.GetFullPath(Path.Combine(assetsDir, "..", ".."));
    string shimsPath = Path.Combine(repoRoot, "scripts", "unity-pure-tests", "UnityEngineShims.cs");
    if (!File.Exists(shimsPath))
    {
        return 0;
    }

    string[] relServices = new[]
    {
        "Scripts/Runtime/ChampionshipRoundService.cs",
        "Scripts/Runtime/MeetConditionsService.cs",
        "Scripts/Runtime/MiddleDistanceTacticsService.cs",
        "Scripts/Runtime/PhotoFinishService.cs",
        "Scripts/Runtime/RelayExchangeService.cs",
        "Scripts/Runtime/RelayLegOptimizer.cs",
        "Scripts/Runtime/VenueRaceBriefingService.cs",
        "Scripts/Experimental/Runtime/FinishLeanService.cs",
        "Scripts/Experimental/Runtime/OpponentPacingService.cs",
        "Scripts/Experimental/Runtime/SeasonFormService.cs",
    };

    var trees = new List<SyntaxTree>
    {
        CSharpSyntaxTree.ParseText(File.ReadAllText(shimsPath), playerOptions, shimsPath)
    };
    int serviceCount = 0;
    foreach (string rel in relServices)
    {
        string full = Path.Combine(assetsDir, rel);
        if (!File.Exists(full))
        {
            Console.Error.WriteLine($"ERROR: Missing pure-C# Unity service for semantic check: {full}");
            return -1;
        }
        trees.Add(CSharpSyntaxTree.ParseText(File.ReadAllText(full), playerOptions, full));
        serviceCount++;
    }

    string? runtimeDir = Path.GetDirectoryName(typeof(object).Assembly.Location);
    if (string.IsNullOrEmpty(runtimeDir) || !Directory.Exists(runtimeDir))
    {
        Console.Error.WriteLine("ERROR: Could not locate .NET runtime assemblies for Roslyn semantic check.");
        return -1;
    }

    var references = new List<MetadataReference>();
    foreach (string dll in Directory.EnumerateFiles(runtimeDir, "*.dll"))
    {
        string name = Path.GetFileName(dll);
        if (name.Contains(".Native", StringComparison.OrdinalIgnoreCase))
        {
            continue;
        }
        if (name.StartsWith("System.", StringComparison.OrdinalIgnoreCase)
            || string.Equals(name, "netstandard.dll", StringComparison.OrdinalIgnoreCase)
            || string.Equals(name, "mscorlib.dll", StringComparison.OrdinalIgnoreCase))
        {
            references.Add(MetadataReference.CreateFromFile(dll));
        }
    }

    CSharpCompilation compilation = CSharpCompilation.Create(
        "RunCyra.PureSemanticCheck",
        syntaxTrees: trees,
        references: references,
        options: new CSharpCompilationOptions(OutputKind.DynamicallyLinkedLibrary)
    );

    int semanticErrors = 0;
    foreach (Diagnostic diag in compilation.GetDiagnostics())
    {
        if (diag.Severity == DiagnosticSeverity.Error)
        {
            FileLinePositionSpan span = diag.Location.GetLineSpan();
            string srcPath = span.Path ?? "<unknown>";
            int line = span.StartLinePosition.Line + 1;
            int col = span.StartLinePosition.Character + 1;
            Console.Error.WriteLine($"{srcPath}({line},{col}): error {diag.Id} [semantic]: {diag.GetMessage()}");
            semanticErrors++;
        }
    }

    Console.WriteLine($"[CSharpSyntaxChecker] Semantic type-check passed for {serviceCount} pure-C# Unity services: {semanticErrors} errors.");
    return semanticErrors == 0 ? serviceCount : -semanticErrors;
}

string[] targets = args.Length > 0 ? args : new[] { Path.Combine("unity", "Assets") };
var csFiles = new SortedSet<string>(StringComparer.Ordinal);
var semanticRoots = new List<string>();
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

        if (Directory.Exists(Path.Combine(full, "Scripts", "Runtime")))
        {
            semanticRoots.Add(full);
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

foreach (string assetsRoot in semanticRoots)
{
    int semResult = RunSemanticTypeCheck(assetsRoot, playerOptions);
    if (semResult < 0)
    {
        failureCount += -semResult;
    }
}

Console.WriteLine($"[CSharpSyntaxChecker] Parsed {csFiles.Count} C# files across {asmdefTotal} .asmdef manifests (player + editor defines): {failureCount} total errors.");
return failureCount == 0 ? 0 : 1;
