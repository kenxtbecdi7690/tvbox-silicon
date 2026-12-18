#if os(tvOS)
import XCTest

/// Fork-only check: a confirmation dialog on a pushed Apple TV page (#272 says these hang tvOS 27). The LX Music source
/// page is pushed from Sources › Music › LX Music, and its Remove Source asks in a dialog.
final class TVDialogUITests: XCTestCase {
    override func setUp() { continueAfterFailure = true }

    private func note(_ text: String) {
        let line = "QA tv \(text)\n"
        print(line, terminator: "")
        if let handle = FileHandle(forWritingAtPath: "/tmp/tvqa/log.txt") { handle.seekToEndOfFile(); handle.write(Data(line.utf8)); handle.closeFile() }
    }

    private func shot(_ name: String) {
        let png = XCUIScreen.main.screenshot().pngRepresentation
        try? png.write(to: URL(fileURLWithPath: "/tmp/tvqa/\(name).png"))
    }

    /// Moves focus with `direction` until `element` has it, at most `times` presses.
    private func focus(_ element: XCUIElement, _ direction: XCUIRemote.Button, times: Int) -> Bool {
        for _ in 0..<times {
            if element.exists, element.hasFocus { return true }
            XCUIRemote.shared.press(direction); usleep(600_000)
        }
        return element.exists && element.hasFocus
    }

    func testLXRemoveSourceDialog() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-qaSection", "music", "-qaPage", "music-sources:lx", "-qaIsolatedData", "1",
                               "-qaSubscription", "http://127.0.0.1:8777/lx.js", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let remote = XCUIRemote.shared
        sleep(25); shot("0-list")
        let source = app.descendants(matching: .any)["music.lx.测试音源"]
        note("source listed: \(source.waitForExistence(timeout: 60))")
        var reached = focus(source, .right, times: 4) || focus(source, .down, times: 6)
        note("source focused: \(reached)")
        remote.press(.select); sleep(4); shot("1-page")
        let remove = app.buttons["Remove Source"]
        note("remove listed: \(remove.waitForExistence(timeout: 15))")
        reached = focus(remove, .down, times: 14)
        note("remove focused: \(reached)")
        guard reached else { shot("1b-no-remove"); return }
        remote.press(.select); sleep(3); shot("2-after-first")
        let armed = app.buttons["Remove Source? Press Again"]
        note("after the first press: dialog \(app.buttons["Remove"].exists) armed \(armed.exists)")
        let start = Date()
        if armed.exists {
            remote.press(.select); sleep(4); shot("3-after-second")
            note("back on the list: \(source.waitForExistence(timeout: 10)) remove there: \(remove.exists) state \(app.state.rawValue) after \(Int(Date().timeIntervalSince(start))) s")
            note("source gone: \(!app.descendants(matching: .any)["music.lx.测试音源"].exists)")
        } else {
            // Leave the dialog without removing, then go back to the list: on a hung page neither press is answered.
            remote.press(.menu); sleep(3); shot("3-after-menu")
            remote.press(.menu); sleep(3); shot("4-after-second-menu")
            note("back on the list: \(source.waitForExistence(timeout: 10)) state: \(app.state.rawValue) after \(Int(Date().timeIntervalSince(start))) s")
            note("remove still there: \(remove.exists) focus: \(remove.exists && remove.hasFocus)")
        }
    }

    /// Probe, nothing fixed yet: Settings › Profiles is a pushed page whose Add Profile asks for a name in an alert. Does
    /// that alert hang tvOS 27 as the dialogs do (#272)?
    func testProfilesAddAlert() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-qaSection", "settings", "-qaPage", "profiles", "-qaIsolatedData", "1",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let remote = XCUIRemote.shared
        sleep(20); shot("p0-page")
        let add = app.buttons["Add Profile"]
        note("profiles add listed: \(add.waitForExistence(timeout: 30))")
        let reached = focus(add, .down, times: 10)
        note("profiles add focused: \(reached)")
        guard reached else { return }
        remote.press(.select); sleep(3); shot("p1-alert")
        note("profiles alert shown: \(app.alerts.firstMatch.exists) field \(app.textFields.firstMatch.exists)")
        let start = Date()
        remote.press(.menu); sleep(3); shot("p2-after-menu")
        note("profiles add back: \(add.waitForExistence(timeout: 10)) alert gone \(!app.alerts.firstMatch.exists) after \(Int(Date().timeIntervalSince(start))) s")
        remote.press(.menu); sleep(3); shot("p3-after-second-menu")
        note("profiles left the page: \(!add.exists) state \(app.state.rawValue) after \(Int(Date().timeIntervalSince(start))) s")
    }

    /// Global Search with twenty sources failing: can the remote move down the Unavailable Sources list to its last
    /// source and the button under it?
    func testUnavailableSourcesScroll() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-qaSection", "search", "-qaQuery", "测试", "-qaSubscription", "http://127.0.0.1:8777/search.json",
                               "-qaIsolatedData", "1", "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let remote = XCUIRemote.shared
        sleep(30); shot("s0-search")
        let unavailable = app.buttons.matching(NSPredicate(format: "label CONTAINS[c] 'unavailable'")).firstMatch
        note("scroll unavailable button: \(unavailable.waitForExistence(timeout: 60)) \(unavailable.exists ? unavailable.label : "-")")
        guard unavailable.exists else { return }
        var reached = false
        for direction in [XCUIRemote.Button.up, .right, .up, .right, .down, .right] where !reached { reached = focus(unavailable, direction, times: 6) }
        note("scroll unavailable focused: \(reached)")
        guard reached else { shot("s0b-no-focus"); return }
        remote.press(.select); sleep(3); shot("s1-list")
        let last = app.staticTexts["坏源20"], leaveOut = app.buttons["Don't Search These Sources"]
        note("scroll first shows: \(app.staticTexts["坏源1"].exists) last on screen: \(last.exists && last.isHittable)")
        for _ in 0..<30 { remote.press(.down); usleep(400_000) }
        sleep(1); shot("s2-after-downs")
        note("scroll after downs: last on screen \(last.exists && last.isHittable) leave-out focused \(leaveOut.exists && leaveOut.hasFocus)")
    }

    /// #4397: five demo songs playing in Now Playing with Left and Right Change Songs on. Does Right go to the next
    /// song (after) rather than 10 seconds ahead (before, where the setting isn't there)?
    func testMusicRemoteSkips() throws {
        let app = XCUIApplication()
        app.launchArguments = ["-qaMusicDemo", "5", "-music.remoteSkipsSongs", "YES", "-qaSection", "Now Playing", "-qaIsolatedData", "1",
                               "-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let remote = XCUIRemote.shared
        sleep(20); shot("m0-playing")
        let titles = ["Hush Room", "Blue Hour", "Still Water", "Glass Tide", "Soft Focus"]
        func showing() -> String { titles.filter { app.staticTexts[$0].exists }.joined(separator: ",") }
        note("music first: \(showing())")
        // A real remote's first click shows the transport bar; Left and Right work on it.
        remote.press(.select); sleep(2); shot("m0b-after-select")
        note("music after select: \(showing())")
        remote.press(.right); sleep(4); shot("m1-after-right")
        note("music after right: \(showing())")
        remote.press(.right); sleep(4); shot("m2-after-second-right")
        note("music after second right: \(showing())")
        remote.press(.left); sleep(4); shot("m3-after-left")
        note("music after left: \(showing())")
    }
}
#endif
