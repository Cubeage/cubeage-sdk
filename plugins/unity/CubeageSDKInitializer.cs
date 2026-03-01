// CubeageSDKInitializer.cs
// Simple bootstrap component. Attach to the same GameObject as CubeageSDK.
// It will automatically call InitAsync on Start.

using System.Collections;
using UnityEngine;

public class CubeageSDKInitializer : MonoBehaviour
{
    IEnumerator Start()
    {
        // Wait until CubeageSDK.Instance is available (Awake runs before Start)
        if (CubeageSDK.Instance == null)
        {
            Debug.LogError("[CubeageSDK] CubeageSDK component not found on this GameObject. " +
                           "Add CubeageSDK before CubeageSDKInitializer.");
            yield break;
        }

        yield return CubeageSDK.Instance.InitAsync(success =>
        {
            if (success)
                Debug.Log("[CubeageSDK] SDK initialized successfully.");
            else
                Debug.LogError("[CubeageSDK] SDK initialization failed.");
        });
    }
}
