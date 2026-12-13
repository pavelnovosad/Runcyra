using UnityEngine;

public class NPCMonorailTrain : MonoBehaviour
{
    public float loopRadius = 142f;
    public float speed = 0.08f; // angular speed
    public float height = 8.5f;

    private float _angle;

    private void Start()
    {
        _angle = Random.Range(0f, Mathf.PI * 2f);
    }

    private void Update()
    {
        _angle += speed * Time.deltaTime;
        
        // Circular position
        Vector3 pos = new Vector3(Mathf.Cos(_angle) * loopRadius, height, Mathf.Sin(_angle) * loopRadius);
        transform.localPosition = pos;

        // Facing direction (tangent of path)
        Vector3 tangent = new Vector3(-Mathf.Sin(_angle), 0f, Mathf.Cos(_angle));
        if (tangent.sqrMagnitude > 0.001f)
        {
            transform.localRotation = Quaternion.LookRotation(tangent, Vector3.up);
        }
    }
}
