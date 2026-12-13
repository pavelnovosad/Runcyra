using NUnit.Framework;
using UnityEngine;

public class RaceAudioServiceTests
{
    [Test]
    public void StadiumTier_MapsToAppropriateReverbSpace()
    {
        Assert.AreEqual(AudioReverbPreset.Off, RaceAudioService.GetStadiumReverbPreset(0));
        Assert.AreEqual(AudioReverbPreset.Concerthall, RaceAudioService.GetStadiumReverbPreset(2));
        Assert.AreEqual(AudioReverbPreset.Auditorium, RaceAudioService.GetStadiumReverbPreset(3));
        Assert.AreEqual(AudioReverbPreset.Arena, RaceAudioService.GetStadiumReverbPreset(5));
    }
}
