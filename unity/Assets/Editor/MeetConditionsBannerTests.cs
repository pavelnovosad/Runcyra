using NUnit.Framework;
using TMPro;
using UnityEngine;

/// <summary>Tests for the meet-conditions banner UI.</summary>
public class MeetConditionsBannerTests
{
    [Test]
    public void Banner_BuildsAndShowsConditions_WithLegalWindTint()
    {
        var canvasGo = new GameObject("Canvas");
        try
        {
            var banner = canvasGo.AddComponent<MeetConditionsBannerUI>();
            banner.Build(canvasGo.transform);
            Assert.IsTrue(banner.IsBuilt);

            banner.SetConditions(new MeetConditionsService.MeetConditions
            {
                windMps = 1.5f, temperatureC = 22f, weather = "clear",
            });

            var label = canvasGo.transform.Find("MeetConditionsBanner/Label").GetComponent<TMP_Text>();
            Assert.IsFalse(string.IsNullOrEmpty(label.text));
            StringAssert.Contains("legal", label.text);
        }
        finally
        {
            Object.DestroyImmediate(canvasGo);
        }
    }

    [Test]
    public void Banner_FlagsWindAided_WithAmberTint()
    {
        var canvasGo = new GameObject("Canvas");
        try
        {
            var banner = canvasGo.AddComponent<MeetConditionsBannerUI>();
            banner.Build(canvasGo.transform);
            banner.SetConditions(new MeetConditionsService.MeetConditions
            {
                windMps = 3.0f, temperatureC = 28f, weather = "windy",
            });

            var label = canvasGo.transform.Find("MeetConditionsBanner/Label").GetComponent<TMP_Text>();
            StringAssert.Contains("wind-aided", label.text);
            // Amber (high red+green, low-ish blue) rather than the green legal tint.
            Assert.Greater(label.color.r, 0.8f);
        }
        finally
        {
            Object.DestroyImmediate(canvasGo);
        }
    }
}
