using System;
using System.Runtime.InteropServices;
using UnityEngine;
using UnityEngine.SceneManagement;

namespace FlutterUnityIntegration
{
    public static class NativeAPI
    {
#if UNITY_IOS && !UNITY_EDITOR
        [DllImport("__Internal")]
        public static extern void OnUnityMessage(string message);

        [DllImport("__Internal")]
        public static extern void OnUnitySceneLoaded(string name, int buildIndex, bool isLoaded, bool IsValid);
#endif

        public static void OnSceneLoaded(Scene scene, LoadSceneMode mode)
        {
#if UNITY_ANDROID
            try
            {
                var jc = new AndroidJavaClass("com.xraph.plugin.flutter_unity_widget.UnityPlayerUtils");
                jc.CallStatic("onUnitySceneLoaded", scene.name, scene.buildIndex, scene.isLoaded, scene.IsValid());
            }
            catch (Exception e)
            {
                Debug.Log(e.Message);
            }
#elif UNITY_IOS && !UNITY_EDITOR
            OnUnitySceneLoaded(scene.name, scene.buildIndex, scene.isLoaded, scene.IsValid());
#endif
        }

        public static void SendMessageToFlutter(string message)
        {
#if UNITY_ANDROID
            try
            {
                var jc = new AndroidJavaClass("com.xraph.plugin.flutter_unity_widget.UnityPlayerUtils");
                jc.CallStatic("onUnityMessage", message);
            }
            catch (Exception e)
            {
                Debug.Log(e.Message);
            }
#elif UNITY_IOS && !UNITY_EDITOR
            OnUnityMessage(message);
#endif
        }

        public static void ShowHostMainWindow()
        {
        }

        public static void UnloadMainWindow()
        {
        }

        public static void QuitUnityWindow()
        {
        }
    }
}
