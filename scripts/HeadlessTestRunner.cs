using System;
using System.Linq;
using System.Reflection;
using NUnit.Framework;

// Minimal reflection runner: executes [Test] methods in the compiled assembly so
// pure-maths suites can be verified without holding the Unity project lock.
public static class HeadlessTestRunner
{
    public static int Main(string[] args)
    {
        var asm = Assembly.GetExecutingAssembly();
        int pass = 0, fail = 0;
        foreach (var type in asm.GetTypes().Where(t => t.IsClass && !t.IsAbstract))
        {
            var tests = type.GetMethods(BindingFlags.Public | BindingFlags.Instance)
                            .Where(m => m.GetCustomAttributes(typeof(TestAttribute), true).Any())
                            .ToArray();
            if (tests.Length == 0) continue;
            if (args.Length > 0 && !type.Name.Contains(args[0])) continue;

            foreach (var m in tests)
            {
                object instance = Activator.CreateInstance(type);
                try
                {
                    m.Invoke(instance, null);
                    pass++;
                    Console.WriteLine($"  PASS  {type.Name}.{m.Name}");
                }
                catch (TargetInvocationException ex)
                {
                    fail++;
                    Console.WriteLine($"  FAIL  {type.Name}.{m.Name}");
                    Console.WriteLine("        " + ex.InnerException.Message.Replace("\n", "\n        "));
                }
            }
        }
        Console.WriteLine($"\n{pass} passed, {fail} failed");
        return fail == 0 ? 0 : 1;
    }
}
