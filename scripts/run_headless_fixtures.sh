#!/bin/bash
# Runs named NUnit fixtures from Assembly-CSharp outside the Unity editor.
#
# scripts/run_pure_tests.sh compiles a hand-picked list of source files, which
# works only for suites whose dependencies you can enumerate. This one compiles
# the WHOLE project with scripts/unity_typecheck.sh and then reflects into the
# result, so a fixture can touch anything that does not need a live engine:
# services, maths, simulation, geometry.
#
# What still will not run here: MonoBehaviour, ScriptableObject.CreateInstance,
# AssetDatabase, the scene graph, rendering. Those need the real EditMode suite.
#
# Fixtures are addressed by type name rather than discovered, because
# Assembly.GetTypes() throws on this assembly outside the editor — the editor-only
# types reference UnityEditor, which cannot load under bare mono.
#
# Fixture names are type names as the assembly sees them, so a fixture inside a
# namespace must be given in full: RunCyra.Tests.FooTests, not FooTests. A name
# that does not resolve is reported as "no fixture named" rather than passing
# silently.
#
# Usage:  scripts/run_headless_fixtures.sh RaceRealismTests [More.Name.Space.Tests ...]
set -u
[ $# -gt 0 ] || {
  echo "usage: $0 <FixtureTypeName> [...]   (full name including namespace)" >&2
  exit 2
}

HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
# shellcheck source=unity_env.sh
source "$HERE/unity_env.sh"
resolve_unity_env
require_unity_contents
UNITY="$UNITY_CONTENTS"
DOTNET="$UNITY/Resources/Scripting/NetCoreRuntime/dotnet"
CSC="$UNITY/Resources/Scripting/DotNetSdkRoslyn/csc.dll"
UE="$UNITY/Resources/Scripting/Managed/UnityEngine"
NETSTD="$UNITY/Resources/Scripting/NetStandard/ref/2.1.0"
SHIMS="$UNITY/Resources/Scripting/NetStandard/compat/2.1.0/shims/netfx"
NUNIT="$UNITY/Resources/PackageManager/BuiltInPackages/com.unity.ext.nunit/net40/unity-custom/nunit.framework.dll"

WORK=${WORK:-$(mktemp -d)}
mkdir -p "$WORK"

# The assembly's identity is its file name, and the runner binds to it by name,
# so this must stay runcyra_typecheck.dll.
OUT="$WORK/runcyra_typecheck.dll" bash "$HERE/unity_typecheck.sh" \
    2>&1 | grep -v "^Microsoft (R)\|^Kompilátor\|^Copyright\|^$"
[ "${PIPESTATUS[0]}" -eq 0 ] || exit 1

# Mono resolves references from the executable's own directory.
cp "$NUNIT" "$WORK/"
cp "$UE"/*.dll "$WORK/" 2>/dev/null

RUNNER=$WORK/runner.cs
cat > "$RUNNER" <<'CS'
using System;
using System.Linq;
using System.Reflection;
using NUnit.Framework;

public static class HeadlessFixtureRunner
{
    public static int Main(string[] args)
    {
        var asm = Assembly.LoadFrom("runcyra_typecheck.dll");
        int pass = 0, fail = 0, missing = 0;
        foreach (var name in args)
        {
            var type = asm.GetType(name);
            if (type == null)
            {
                Console.WriteLine("  ????  no fixture named " + name);
                missing++;
                continue;
            }

            var methods = type.GetMethods(BindingFlags.Public | BindingFlags.Instance);
            var setUps  = methods.Where(m => m.GetCustomAttributes(typeof(SetUpAttribute), true).Any());
            var tests   = methods.Where(m => m.GetCustomAttributes(typeof(TestAttribute), true).Any());

            foreach (var m in tests)
            {
                object instance = Activator.CreateInstance(type);
                try
                {
                    foreach (var su in setUps) su.Invoke(instance, null);
                    m.Invoke(instance, null);
                    pass++;
                    Console.WriteLine("  PASS  " + type.Name + "." + m.Name);
                }
                catch (TargetInvocationException ex)
                {
                    fail++;
                    Console.WriteLine("  FAIL  " + type.Name + "." + m.Name);
                    Console.WriteLine("        " + ex.InnerException.Message.Replace("\n", "\n        "));
                }
            }
        }
        Console.WriteLine();
        Console.WriteLine(pass + " passed, " + fail + " failed"
                          + (missing > 0 ? ", " + missing + " not found" : ""));
        return (fail == 0 && missing == 0) ? 0 : 1;
    }
}
CS

RSP=$(mktemp)
{
  echo "-target:exe"
  echo "-out:$WORK/fixtures.exe"
  echo "-nostdlib+"
  echo "-langversion:9.0"
  for dll in "$NETSTD"/*.dll; do echo "-r:$dll"; done
  for dll in "$SHIMS"/*.dll; do echo "-r:$dll"; done
  for dll in "$UE"/*.dll;     do echo "-r:$dll"; done
  echo "-r:$NUNIT"
  echo "$RUNNER"
} > "$RSP"
"$DOTNET" "$CSC" "@$RSP" 2>&1 | grep -v ": warning \|^Microsoft (R)\|^Kompilátor\|^Copyright\|^$"
rc=${PIPESTATUS[0]}
rm -f "$RSP"
[ "$rc" -eq 0 ] || exit "$rc"

cd "$WORK" && mono fixtures.exe "$@"
