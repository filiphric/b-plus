import static org.openqa.selenium.support.ui.ExpectedConditions.*;

import java.time.Duration;
import java.util.stream.IntStream;
import org.junit.jupiter.api.*;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.MethodSource;
import org.openqa.selenium.By;
import org.openqa.selenium.WebDriver;
import org.openqa.selenium.WindowType;
import org.openqa.selenium.bidi.browsingcontext.*;
import org.openqa.selenium.bidi.module.Browser;
import org.openqa.selenium.chrome.*;
import org.openqa.selenium.support.ui.WebDriverWait;

/** Same steps as the b-plus, Playwright and Cypress tests. Each test gets its own cookies, storage and tab. */
class TodoTest {
    static WebDriver driver;
    static Browser browser;
    String user;

    static IntStream todos() { return IntStream.rangeClosed(1, Integer.getInteger("tests", 10)); }

    @BeforeAll static void start() {
        var options = new ChromeOptions();
        options.setBinary(System.getenv("CHROME"));
        options.addArguments("--headless=new", "--window-size=1280,720");
        options.setCapability("webSocketUrl", true);
        driver = new ChromeDriver(options);
        browser = new Browser(driver);
    }

    @AfterAll static void stop() { driver.quit(); }

    @BeforeEach void isolate() {
        user = browser.createUserContext();
        var tab = new CreateContextParameters(WindowType.TAB).userContext(user);
        driver.switchTo().window(new BrowsingContext(driver, tab).getId());
    }

    @AfterEach void discard() { browser.removeUserContext(user); }

    @ParameterizedTest(name = "todo {0}") @MethodSource("todos")
    void todo(int i) {
        var wait = new WebDriverWait(driver, Duration.ofSeconds(5));
        driver.get("http://127.0.0.1:18479/");
        wait.until(elementToBeClickable(By.cssSelector("input"))).sendKeys("buy milk");
        wait.until(elementToBeClickable(By.cssSelector("button"))).click();
        wait.until(numberOfElementsToBe(By.cssSelector("li"), 1));
        wait.until(textToBe(By.cssSelector("li"), "buy milk"));
    }
}
