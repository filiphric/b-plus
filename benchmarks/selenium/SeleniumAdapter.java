import static org.openqa.selenium.support.ui.ExpectedConditions.*;

import java.io.IOException;
import java.net.URL;
import java.nio.file.*;
import java.time.Duration;
import java.util.*;
import org.openqa.selenium.*;
import org.openqa.selenium.interactions.Actions;
import org.openqa.selenium.json.Json;
import org.openqa.selenium.remote.*;
import org.openqa.selenium.remote.codec.w3c.*;
import org.openqa.selenium.support.ui.WebDriverWait;

/** Selenium counterpart of bench/adapters.mjs: same session, plan, in-page waits and output. */
public class SeleniumAdapter {
    static final int TIMEOUT = 5000;

    /** Attaches to the session that the harness created, like the other clients do. */
    static class Attach extends HttpCommandExecutor {
        final Map<String, Object> session;
        Attach(URL url, Map<String, Object> session) { super(url); this.session = session; }
        @Override public Response execute(Command command) throws IOException {
            if (!DriverCommand.NEW_SESSION.equals(command.getName())) return super.execute(command);
            try {
                for (var entry : Map.of("commandCodec", new W3CHttpCommandCodec(), "responseCodec", new W3CHttpResponseCodec()).entrySet()) {
                    var field = HttpCommandExecutor.class.getDeclaredField(entry.getKey());
                    field.setAccessible(true);
                    field.set(this, entry.getValue());
                }
            } catch (ReflectiveOperationException e) { throw new IOException(e); }
            var response = new Response(new SessionId((String) session.get("sessionId")));
            response.setState("success");
            response.setValue(session.get("capabilities"));
            return response;
        }
    }

    static RemoteWebDriver driver;
    static WebDriverWait wait;
    static String url;
    static Map<String, String> atoms;

    static Object evaluate(String expression) { return driver.executeScript("return " + expression); }
    static void keys(CharSequence text) { new Actions(driver).sendKeys(text).perform(); }
    static void chord(Keys modifier, String key) { new Actions(driver).keyDown(modifier).sendKeys(key).keyUp(modifier).perform(); }

    static void run(String action, String arg, String expected) {
        switch (action) {
            case "Setup" -> {
                driver.get(url + "__bplus-fixture.html");
                var result = evaluate("(" + atoms.get("fixture") + ")(" + new Json().toJson(arg) + ")");
                if (!"ready".equals(result)) throw new IllegalStateException("Fixture did not initialize");
            }
            case "Navigate" -> driver.get(url + arg);
            case "Reload" -> driver.navigate().refresh();
            case "Present" -> wait.until(presenceOfElementLocated(By.cssSelector(arg)));
            case "Click", "Edit" -> wait.until(elementToBeClickable(By.cssSelector(arg))).click();
            case "Type" -> keys(arg);
            case "Submit" -> keys(arg + Keys.ENTER);
            case "Press" -> {
                switch (arg) {
                    case "Meta+k" -> chord(Keys.META, "k");
                    case "SelectAll" -> chord(Keys.META, "a");
                    case "Escape" -> keys(Keys.ESCAPE);
                    case "F2" -> keys(Keys.F2);
                    default -> throw new IllegalArgumentException(arg);
                }
            }
            case "Expect" -> {
                var actual = evaluate("(" + atoms.get("wait") + ")(()=>(" + arg + ")," + new Json().toJson(expected) + "," + TIMEOUT + ")");
                if (!expected.equals(actual)) throw new IllegalStateException(arg + ": expected " + expected + ", got " + actual);
            }
            default -> throw new IllegalArgumentException(action);
        }
    }

    @SuppressWarnings("unchecked")
    public static void main(String[] args) throws Exception {
        String tool = args[0];
        url = args[3];
        if (!url.startsWith("http://127.0.0.1:") || !url.equals(System.getenv("BPLUS_FIXTURE_URL")))
            throw new IllegalStateException("Run via scripts/run.sh with a disposable workshop fixture");
        long load = System.nanoTime();
        var json = new Json();
        var session = (Map<String, Object>) ((Map<String, Object>) json.toType(Files.readString(Path.of(args[1])), Json.MAP_TYPE)).get("value");
        List<Map<String, Object>> steps = json.toType(Files.readString(Path.of(args[2])), List.class);
        atoms = json.toType(Files.readString(Path.of(args[4])), Map.class);
        long importNs = System.nanoTime() - load;

        long init = System.nanoTime();
        var executor = new Attach(new URL(System.getenv("BPLUS_DRIVER_URL")), session);
        driver = new RemoteWebDriver(executor, new ImmutableCapabilities());
        wait = new WebDriverWait(driver, Duration.ofMillis(TIMEOUT));
        // Poll every 10 ms like the WebdriverIO client. selenium-default keeps Selenium's own 500 ms.
        if (!tool.equals("selenium-default")) wait.pollingEvery(Duration.ofMillis(10));
        long attachNs = System.nanoTime() - init;

        var stepsNs = new ArrayList<Long>();
        long e2e = 0, setup = 0;
        for (var step : steps) {
            String action = (String) step.get("action"), arg = (String) step.get("arg");
            long before = System.nanoTime();
            try { run(action, arg, (String) step.get("expected")); }
            catch (RuntimeException e) {
                System.err.println("Error: " + step.get("stage") + " / " + action + " / " + arg + " | " + e.getClass().getSimpleName() + ": " + e.getMessage().lines().findFirst().orElse(""));
                System.exit(1);
            }
            long duration = System.nanoTime() - before;
            if (action.equals("Setup")) { setup += duration; stepsNs.add(0L); }
            else { e2e += duration; stepsNs.add(duration); }
        }
        var evalNs = new ArrayList<Long>();
        for (int i = 0; i < 110; i++) {
            long before = System.nanoTime();
            Object title = evaluate("document.title");
            long duration = System.nanoTime() - before;
            if (!"Trello App".equals(title)) throw new IllegalStateException("Unexpected title " + title);
            if (i >= 10) evalNs.add(duration);
        }
        System.out.println("{\"import_ns\":" + importNs + ",\"attach_ns\":" + attachNs + ",\"e2e_ns\":" + e2e + ",\"setup_ns\":" + setup + ",\"steps_ns\":" + stepsNs + ",\"eval_ns\":" + evalNs + "}");
        // The harness deletes the session after measuring the client.
        executor.close();
    }
}
