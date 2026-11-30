namespace backend.Tests;

public class AppVersionTests
{
    [Fact]
    public void ResolveReturnsConfiguredVersion()
    {
        Assert.Equal("v2", AppVersion.Resolve("v2"));
    }

    [Theory]
    [InlineData(null)]
    [InlineData("")]
    [InlineData("   ")]
    public void ResolveFallsBackToUnknown(string? configured)
    {
        Assert.Equal("unknown", AppVersion.Resolve(configured));
    }
}
