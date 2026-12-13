using UnityEngine;

namespace FlutterUnityIntegration
{
    public class UnityMessageManager : MonoBehaviour
    {
        public void SendMessageToFlutter(string message)
        {
            NativeAPI.SendMessageToFlutter(message);
        }
    }
}
