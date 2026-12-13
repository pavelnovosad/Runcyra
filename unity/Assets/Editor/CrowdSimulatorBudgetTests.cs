using NUnit.Framework;
using RunCyra.Stadium;

public class CrowdSimulatorBudgetTests
{
    [TestCase(0, 0)]
    [TestCase(25, 25)]
    [TestCase(1_200, 180)]
    [TestCase(80_000, 180)]
    public void RainUmbrellas_AreBoundedForMobile(int seats, int expected)
    {
        Assert.AreEqual(expected, CrowdSimulator.GetRainUmbrellaCount(seats));
    }
}
