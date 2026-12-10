
namespace LifePilot.Tests;

public class BasicTests
{
    [Fact]
    public void Math_ShouldWork()
    {
        Assert.Equal(5, 2 + 2);
    }

    [Fact]
    public void ProductName_ShouldNotBeEmpty()
    {
        string productName = "Milk";

        Assert.False(string.IsNullOrWhiteSpace(productName));
    }
}
