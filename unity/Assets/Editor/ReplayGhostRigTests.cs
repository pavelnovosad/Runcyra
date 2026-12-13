using NUnit.Framework;
using UnityEngine;

/// <summary>Tests for the replay ghost playback service.</summary>
public class ReplayGhostRigTests
{
    [Test]
    public void Playback_FollowsRecordedSamplesAndStops()
    {
        var runner = new GameObject("ReplaySourceRunner").transform;
        var ghost = new GameObject("GhostRoot").transform;
        try
        {
            var recorder = new RaceReplayRecorder();
            runner.localPosition = new Vector3(0f, 0.2f, 0f);
            recorder.Capture(0.0f, 0.0f, runner, 0f, 0.5f);
            runner.localPosition = new Vector3(0f, 0.2f, 9.5f);
            recorder.Capture(1.0f, 0.5f, runner, 9.5f, 0.8f);
            runner.localPosition = new Vector3(0f, 0.2f, 20f);
            recorder.Capture(2.0f, 1.0f, runner, 10.5f, 0.9f);

            var playback = new RaceReplayPlaybackService(recorder, ghost);

            playback.Start(leadInSeconds: 2.0f);
            Assert.IsTrue(playback.Playing, "playback starts with recorded samples");
            Assert.IsTrue(ghost.gameObject.activeSelf, "ghost shows during playback");

            Assert.IsTrue(playback.Tick(0.5f), "tick advances through the recording");
            Assert.Greater(ghost.localPosition.z, 0f, "ghost moves along the recorded path");
            Assert.AreEqual(playback.VisualOffset.x, ghost.localPosition.x, 1e-3f,
                "ghost rides beside the lane by the visual offset");

            playback.Stop();
            Assert.IsFalse(playback.Playing, "stop ends playback");
            Assert.IsFalse(ghost.gameObject.activeSelf, "ghost hides when the replay ends");
        }
        finally
        {
            Object.DestroyImmediate(runner.gameObject);
            Object.DestroyImmediate(ghost.gameObject);
        }
    }

    [Test]
    public void ReplayRecorder_SaveAndLoadJson_PreservesSamples()
    {
        var recorder = new RaceReplayRecorder();
        var runner = new GameObject("ReplaySourceRunner").transform;
        try
        {
            runner.localPosition = new Vector3(0f, 0.2f, 0f);
            recorder.Capture(0.0f, 0.0f, runner, 0f, 0.5f);
            runner.localPosition = new Vector3(0f, 0.2f, 9.5f);
            recorder.Capture(1.0f, 0.5f, runner, 9.5f, 0.8f);

            var path = System.IO.Path.Combine(Application.temporaryCachePath, "temp_pb_run.json");
            recorder.SaveToJson(path);

            var newRecorder = new RaceReplayRecorder();
            newRecorder.LoadFromJson(path);

            Assert.AreEqual(2, newRecorder.Samples.Count);
            Assert.AreEqual(0.0f, newRecorder.Samples[0].Time);
            Assert.AreEqual(9.5f, newRecorder.Samples[1].Speed);

            if (System.IO.File.Exists(path))
            {
                System.IO.File.Delete(path);
            }
        }
        finally
        {
            Object.DestroyImmediate(runner.gameObject);
        }
    }
}
