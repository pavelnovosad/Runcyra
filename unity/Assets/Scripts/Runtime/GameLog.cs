using System.Diagnostics;
using UnityEngine;
using Debug = UnityEngine.Debug;

namespace RunCyra
{
    /// <summary>
    /// Centralised logging facade.
    ///
    /// <para><see cref="Log"/> and <see cref="Warn"/> are compiled out of release player builds
    /// via <see cref="ConditionalAttribute"/> — the calls (and their argument evaluation) are
    /// stripped entirely by the compiler, so verbose diagnostics cost nothing on a shipped device
    /// and never spam the player log. Only the <c>UNITY_EDITOR</c> and <c>DEVELOPMENT_BUILD</c>
    /// configurations keep them.</para>
    ///
    /// <para><see cref="Error"/> is always compiled in: real failures must surface in production
    /// crash/diagnostic tooling.</para>
    ///
    /// Replace bare <c>Debug.Log(...)</c> calls with <c>GameLog.Log(...)</c> so logging policy is
    /// controlled in one place.
    /// </summary>
    public static class GameLog
    {
        [Conditional("UNITY_EDITOR"), Conditional("DEVELOPMENT_BUILD")]
        public static void Log(object message, Object context = null)
        {
            if (context != null) Debug.Log(message, context);
            else Debug.Log(message);
        }

        [Conditional("UNITY_EDITOR"), Conditional("DEVELOPMENT_BUILD")]
        public static void Warn(object message, Object context = null)
        {
            if (context != null) Debug.LogWarning(message, context);
            else Debug.LogWarning(message);
        }

        /// <summary>Always logged — kept in release builds so production failures are visible.</summary>
        public static void Error(object message, Object context = null)
        {
            if (context != null) Debug.LogError(message, context);
            else Debug.LogError(message);
        }

        /// <summary>Always logged. Use for caught exceptions you do not want to swallow silently.</summary>
        public static void Exception(System.Exception exception, Object context = null)
        {
            if (context != null) Debug.LogException(exception, context);
            else Debug.LogException(exception);
        }
    }
}
