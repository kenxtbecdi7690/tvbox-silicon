import XCTest
final class PictureTests: XCTestCase {
    private let common = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
    @MainActor private func shot(_ name: String) {
        let folder = (try? String(contentsOfFile: "/tmp/qa/folder.txt", encoding: .utf8))?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "/tmp/qa"
        try? XCUIScreen.main.screenshot().pngRepresentation.write(to: URL(fileURLWithPath: folder + "/" + name + ".png"))
    }
    /// Closes a What's New or update page that covers the app.
    @MainActor private func uncover(_ app: XCUIApplication) {
        for title in ["以后再说", "继续", "完成", "好"] { let button = app.buttons[title].firstMatch; if button.exists, button.isHittable { button.tap(); sleep(2); line("closed a page with " + title) } }
    }
    @MainActor private func line(_ text: String) { print("QA edit " + text) }
    /// A search still running with sources that failed: do the buttons widen the page?
    @MainActor private func search(_ name: String, _ extra: [String]) {
        let app = XCUIApplication()
        app.launchArguments = ["-qaSection", "search", "-qaQuery", "测试", "-qaSubscription", "http://127.0.0.1:8777/search.json", "-AppleLanguages", "(en)", "-AppleLocale", "en_US", "-searchSources.keys.v1", "(qa-left-out)"] + extra
        app.launch()
        let stop = app.buttons["Stop"].firstMatch
        line("search \(name) running: \(stop.waitForExistence(timeout: 60))")
        sleep(2); uncover(app); for title in ["OK"] { let b = app.buttons[title].firstMatch; if b.exists { b.tap(); sleep(1) } }
        shot("search-\(name)-1-running")
        line("search \(name) field \(app.searchFields.firstMatch.frame) title \(app.staticTexts["Global Search"].firstMatch.frame)")
        let width = app.windows.firstMatch.frame.width
        for title in ["Stop", "16 unavailable", "10 unavailable", "12 unavailable", "14 unavailable"] { let button = app.buttons[title].firstMatch; line("search \(name) \(title): \(button.exists ? "\(button.frame)" : "not there") of \(width)") }
        if stop.exists { stop.tap(); sleep(2); shot("search-\(name)-2-stopped") }
    }
    @MainActor func testSearch() { search("plain", []) }
    @MainActor func testSearchLarge() { search("large", ["-UIPreferredContentSizeCategoryName", "UICTContentSizeCategoryXL"]) }
    /// The source picker opens on the first source: is its top under the search field?
    @MainActor func testPicker() {
        let app = XCUIApplication()
        app.launchArguments = ["-qaSection", "home", "-qaSubscription", "http://127.0.0.1:8777/search.json"] + common
        app.launch(); sleep(28); uncover(app); shot("picker-0-home")
        let change = app.buttons["recommendations.switch"].firstMatch
        for _ in 0..<4 where !(change.exists && change.isHittable) { app.swipeUp(); sleep(1) }
        guard change.exists else { line("picker: no switch"); return }
        change.tap(); usleep(300_000); shot("picker-1-opening"); sleep(3); shot("picker-2-open")
        for field in app.searchFields.allElementsBoundByIndex { line("picker field \(field.frame)") }
        for text in ["测试源一", "测试源二", "坏源1"] { let row = app.staticTexts[text].firstMatch; line("picker \(text) \(row.exists ? row.frame : .zero)") }
    }
    /// A live channel on an upright phone, every button shown.
    @MainActor func testLive() {
        let app = XCUIApplication()
        app.launchArguments = ["-qaSection", "live", "-qaPage", "channels:0", "-qaSubscription", "http://127.0.0.1:8777/home.json"] + common
        app.launch(); sleep(28); uncover(app); shot("live-0-list")
        let channel = app.staticTexts["测试频道"].firstMatch
        guard channel.exists else { line("live: no channel"); return }
        channel.tap(); sleep(8)
        if !app.buttons["player.close"].exists { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap(); sleep(1) }
        shot("live-1-player")
        let width = app.windows.firstMatch.frame.width
        for id in ["player.close", "player.liveRefresh", "player.favorite", "player.pip", "player.danmakuMenu", "player.rotate", "player.qualityMenu", "player.options"] {
            let button = app.descendants(matching: .any)[id].firstMatch
            line("live \(id): \(button.exists ? "\(button.frame)" : "not there") of \(width)")
        }
        let options = app.buttons["player.options"].firstMatch
        if options.exists { options.tap(); sleep(2); shot("live-2-options") }
        // #7591: Always Show, tapped in the open menu, adds Transparent Background under it. Does the row stay on the menu?
        let always = app.descendants(matching: .any)["始终显示"].firstMatch
        for _ in 0..<5 where !(always.exists && always.isHittable) { app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.7)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4))); sleep(1) }
        line("live always: \(always.exists ? "\(always.frame)" : "not there")")
        guard always.exists else { return }
        shot("live-3-before-tap"); always.tap(); sleep(2); shot("live-4-after-tap")
        for name in ["始终显示", "透明背景", "频道列表", "电量百分比"] {
            let item = app.descendants(matching: .any)[name].firstMatch
            line("live menu \(name): \(item.exists ? "\(item.frame)" : "not there")")
        }
    }
    @MainActor func testFewPages() { run("few", "pages") }
    @MainActor func testFewScroll() { run("few", "scroll") }
    @MainActor func testManyPages() { run("many", "pages") }
    @MainActor func testManyScroll() { run("many", "scroll") }
    /// Every section off but the hero: is Edit Watch Now still there?
    @MainActor func testEditButton() {
        let app = XCUIApplication()
        app.launchArguments = ["-qaSection", "home", "-qaSubscription", "http://127.0.0.1:8777/sub.json", "-qaFakeHistory", "1",
                               "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch(); sleep(28); uncover(app); shot("edit-0-open")
        let edit = app.descendants(matching: .any)["home.edit"].firstMatch
        for _ in 0..<12 where !(edit.exists && edit.isHittable) { app.swipeUp(); usleep(700_000) }
        shot("edit-1-foot")
        guard edit.exists else { print("QA edit: not found at first"); return }
        edit.tap(); sleep(3); shot("edit-2-editor")
        for index in 0..<app.switches.count {
            let item = app.switches.element(boundBy: index)
            if item.exists, item.frame.minY > 190, (item.value as? String) == "1" {
                item.coordinate(withNormalizedOffset: CGVector(dx: 0.92, dy: 0.5)).tap(); usleep(700_000)
            }
        }
        shot("edit-3-switched-off")
        app.navigationBars.buttons.firstMatch.tap(); sleep(3); shot("edit-4-back")
        print("QA edit after switching off: exists \(edit.exists) hittable \(edit.exists && edit.isHittable)")
        app.swipeUp(); sleep(2); shot("edit-5-scrolled")
        print("QA edit after scrolling: exists \(edit.exists) hittable \(edit.exists && edit.isHittable)")
        app.terminate(); app.launch(); sleep(20); shot("edit-6-relaunched")
        print("QA edit after opening again: exists \(edit.exists) hittable \(edit.exists && edit.isHittable)")
    }
    @MainActor func testRemoveSource() {
        let common = ["-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        let app = XCUIApplication()
        app.launchArguments = ["-qaSection", "music", "-qaPage", "music-sources:lx", "-qaSubscription", "http://127.0.0.1:8777/lx.js"] + common
        app.launch(); sleep(15); uncover(app)
        let source = app.descendants(matching: .any)["music.lx.测试音源"].firstMatch
        let found = source.waitForExistence(timeout: 90); shot("lx-0-list"); line("lx source listed: \(found)")
        guard found else { return }
        source.tap(); sleep(4)
        for (name, side) in [("portrait", UIDeviceOrientation.portrait), ("landscape", .landscapeLeft)] {
            XCUIDevice.shared.orientation = side; sleep(3)
            shot("lx-\(name)-1-page")
            let row = app.buttons["music.lx.remove"]
            for _ in 0..<4 where !(row.exists && row.isHittable) { app.swipeUp(); sleep(1) }
            guard row.exists else { shot("lx-\(name)-no-row"); continue }
            row.tap(); sleep(3); shot("lx-\(name)-2-asked")
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.15)).tap(); sleep(2)
        }
        XCUIDevice.shared.orientation = .portrait
    }
    @MainActor private func on(_ app: XCUIApplication, _ mode: String) {
        if mode == "pages" { app.swipeLeft() } else { app.swipeUp(velocity: .slow) }
        sleep(2)
    }
    @MainActor private func run(_ book: String, _ mode: String) {
        let app = XCUIApplication()
        app.launchArguments = ["-qaIsolatedData", "1", "-qaSection", "novels", "-qaNovelImport", "/tmp/qa/\(book).epub",
                               "-novel.pageTurn", mode, "-AppleLanguages", "(zh-Hans)", "-AppleLocale", "zh_CN"]
        app.launch()
        let card = app.descendants(matching: .any).matching(NSPredicate(format: "identifier BEGINSWITH 'novel.shelf.book.'")).firstMatch
        guard card.waitForExistence(timeout: 90) else { shot("\(book)-\(mode)-no-book"); line("no book"); return }
        sleep(2); card.tap(); sleep(8)
        shot("\(book)-\(mode)-0-open")
        if book == "few" {
            XCUIDevice.shared.press(.home); sleep(6)
            shot("\(book)-\(mode)-1-home")
            app.activate(); sleep(4)
            shot("\(book)-\(mode)-2-back")
        }
        for step in 3...10 { on(app, mode); shot("\(book)-\(mode)-\(step)") }
    }
    /// Casting to a DLNA TV: does the player put its own controls over the cast panel?
    @MainActor func testCast() {
        let app = XCUIApplication()
        app.launchArguments = ["-qaSection", "home", "-qaSubscription", "http://127.0.0.1:8777/home.json", "-qaPlay", "ok1:1", "-qaCast", "QA 客厅电视", "-qaPlayOnDelay", "6"] + common
        app.launch()
        let panel = app.descendants(matching: .any)["player.castPanel"].firstMatch
        line("cast panel: \(panel.waitForExistence(timeout: 75))"); uncover(app); sleep(3); shot("cast-1-panel")
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.12)).tap(); usleep(600_000); shot("cast-2-tapped")
        for id in ["player.castPanel", "player.playHere", "player.seek", "player.playPause", "player.speed", "player.fullScreen", "player.close"] {
            let item = app.descendants(matching: .any)[id].firstMatch
            line("cast \(id): \(item.exists ? "\(item.frame)" : "not there")")
        }
    }
    /// A long press on the mini player above the tab bar: is its preview whole?
    @MainActor func testMiniMenu() {
        let app = XCUIApplication()
        app.launchArguments = ["-qaSection", "music", "-qaMusicDemo", "3", "-qaMusicStayOnPage", "1"] + common
        app.launch(); sleep(20); uncover(app); shot("mini-0-playing")
        // The mini player sits just over the tab bar (86% down on an iPhone 17); its title is pressed.
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.3, dy: 0.86)).press(forDuration: 1.2)
        sleep(2); shot("mini-1-menu")
        line("mini stop menu: \(app.buttons["停止"].exists)")
    }
    /// #7375: Settings' Playback card held at its edge. run.sh takes screenshots while /tmp/qa/pressing exists.
    @MainActor func testSettingsPress() {
        let app = XCUIApplication()
        app.launchArguments = ["-qaSection", "settings"] + common
        app.launch(); sleep(20); uncover(app)
        let tile = app.descendants(matching: .any)["settings.playback"].firstMatch
        line("settings tile: \(tile.exists ? "\(tile.frame)" : "not there")")
        shot("settings-0")
        guard tile.exists else { return }
        FileManager.default.createFile(atPath: "/tmp/qa/pressing", contents: nil)
        tile.coordinate(withNormalizedOffset: CGVector(dx: 0.06, dy: 0.5)).press(forDuration: 4)
        try? FileManager.default.removeItem(atPath: "/tmp/qa/pressing")
        sleep(1); shot("settings-1-released")
    }
    /// #7639: Discover on an iPad held sideways, its cover still loading: do the dots reach the right edge, with the
    /// sidebar and with the top bar?
    @MainActor func testPadDots() {
        for (name, extra) in [("sidebar", ["-ipadStartsInTopBar", "NO"]), ("topbar", ["-ipadStartsInTopBar", "YES"])] {
            XCUIDevice.shared.orientation = .landscapeLeft
            let app = XCUIApplication()
            app.launchArguments = ["-qaSection", "Discover"] + extra + common
            app.launch(); sleep(25); uncover(app); sleep(5)
            line("pad \(name) window \(app.windows.firstMatch.frame)")
            shot("pad-\(name)")
            app.terminate()
        }
    }
    /// #7655: Sources with a subscription of 770 sources and 21 live playlists, on this phone: are the counts and the
    /// time on its card whole?
    @MainActor func testSourcesCards() {
        let app = XCUIApplication()
        app.launchArguments = ["-qaSection", "Sources", "-qaSubscription", "http://127.0.0.1:8777/big.json"] + common
        app.launch(); sleep(30); uncover(app); sleep(3)
        let width = Int(app.windows.firstMatch.frame.width)
        shot("sources-\(width)")
        for t in app.staticTexts.allElementsBoundByIndex where t.label.contains("个来源") || t.label.contains("个直播") || t.label.contains("更新于") || t.label.contains("…") {
            line("sources \(width) text '\(t.label)' \(t.frame)")
        }
    }
    /// A tour of the iPad: every section, held sideways and upright, with a subscription loaded.
    @MainActor func testPadTour() {
        let sections = ["Watch Now", "Discover", "Live TV", "Music", "Manga", "Novels", "Sources", "Cloud Files",
                        "Favorites", "Playback History", "Downloads", "Global Search", "Settings"]
        for (name, orientation) in [("land", UIDeviceOrientation.landscapeLeft), ("port", UIDeviceOrientation.portrait)] {
            XCUIDevice.shared.orientation = orientation
            for section in sections {
                let app = XCUIApplication()
                app.launchArguments = ["-qaSection", section, "-qaSubscription", "http://127.0.0.1:8777/home.json"] + common
                app.launch(); sleep(10); uncover(app); sleep(2)
                shot("tour-\(name)-\(section.replacingOccurrences(of: " ", with: "_"))")
                app.terminate()
            }
        }
    }

    /// #7840: Watch Now's hero swiped to its next title and back, filmed while it changes (run.sh): a white flash
    /// between the two covers shows in the frames.
    @MainActor func testWatchNowSwipe() {
        let app = XCUIApplication()
        app.launchArguments = ["-qaSection", "home", "-qaSubscription", "http://127.0.0.1:8777/home.json", "-qaFakeHistory", "1"] + common
        app.launch(); sleep(30); uncover(app); sleep(8); shot("watch-0")
        let hero = app.descendants(matching: .any)["home.upNext"].firstMatch
        line("watch hero \(hero.exists ? "\(hero.frame)" : "not there")")
        FileManager.default.createFile(atPath: "/tmp/qa/recording", contents: nil)
        sleep(3)
        let right = app.coordinate(withNormalizedOffset: CGVector(dx: 0.85, dy: 0.3)), left = app.coordinate(withNormalizedOffset: CGVector(dx: 0.1, dy: 0.3))
        right.press(forDuration: 0.05, thenDragTo: left); sleep(3); shot("watch-1-next")
        left.press(forDuration: 0.05, thenDragTo: right); sleep(3); shot("watch-2-back")
        try? FileManager.default.removeItem(atPath: "/tmp/qa/recording")
        sleep(2)
    }
    /// #7858: Up Next scrolled down and a song near its end chosen: do songs still show under it?
    @MainActor func testUpNextJump() {
        let app = XCUIApplication()
        app.launchArguments = ["-qaSection", "music", "-qaMusicDemo", "36", "-qaNowPlaying", "queue", "-qaMute", "1"] + common
        app.launch(); sleep(25); uncover(app); sleep(3); shot("upnext-0")
        // Music may sit in More: the player opens from the mini player, on the queue (-qaNowPlaying queue).
        let mini = app.staticTexts["Hush Room"].firstMatch
        if mini.exists, mini.frame.minY > 500 { mini.tap(); sleep(4); shot("upnext-0b-player") }
        let titles = ["Hush Room", "Blue Hour", "Still Water", "Glass Tide", "Soft Focus", "Night Line", "Red Drift",
                      "Paper Moon", "Low Sun", "Salt Air", "Neon Rain", "Slow Bloom"]
        func rows() -> [XCUIElement] {
            app.staticTexts.allElementsBoundByIndex.filter { t in t.frame.minY > 200 && titles.contains { t.label.hasPrefix($0) } && t.isHittable }
        }
        line("upnext at first: \(rows().map { "\($0.label)@\(Int($0.frame.minY))" })")
        for _ in 0..<5 {
            app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.8)).press(forDuration: 0.05, thenDragTo: app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.4)))
            usleep(700_000)
        }
        sleep(1); shot("upnext-1-scrolled")
        let before = rows()
        line("upnext scrolled: \(before.map { "\($0.label)@\(Int($0.frame.minY))" })")
        guard let pick = before.last else { line("upnext: no row to choose"); return }
        line("upnext choose \(pick.label)"); pick.tap(); sleep(3); shot("upnext-2-chosen")
        line("upnext after choosing: \(rows().map { "\($0.label)@\(Int($0.frame.minY))" })")
    }

    /// #7877: More's top-right menu: is Edit Tab Bar in it, and does it open the editor?
    @MainActor func testMoreEditTabBar() {
        let app = XCUIApplication()
        app.launchArguments = ["-qaSection", "more"] + common
        app.launch(); sleep(25); uncover(app); shot("more-0")
        let menu = app.descendants(matching: .any)["more.layout"].firstMatch
        line("more menu \(menu.exists ? "\(menu.frame)" : "not there")")
        guard menu.exists else { return }
        menu.tap(); sleep(2); shot("more-1-menu")
        let edit = app.descendants(matching: .any)["more.editTabBar"].firstMatch
        line("more edit item \(edit.exists ? "\(edit.frame)" : "not there")")
        guard edit.exists else { return }
        edit.tap(); sleep(3); shot("more-2-editor")
        line("more editor title: \(app.navigationBars.staticTexts.allElementsBoundByIndex.map(\.label))")
    }

    /// #7101: a video playing, its options opened: is Copy Video Address there, and does it copy the address?
    @MainActor func testCopyVideoAddress() {
        let app = XCUIApplication()
        app.launchArguments = ["-qaSection", "home", "-qaSubscription", "http://127.0.0.1:8777/home.json", "-qaPlay", "ok1:1"] + common
        app.launch(); sleep(30); uncover(app)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.3)).tap(); sleep(1)
        let options = app.descendants(matching: .any)["player.options"].firstMatch
        line("copy options \(options.exists ? "\(options.frame)" : "not there")")
        guard options.exists else { shot("copy-0-no-options"); return }
        options.tap(); sleep(2); shot("copy-1-menu")
        let copy = app.descendants(matching: .any)["player.copyAddress"].firstMatch
        for _ in 0..<4 where !(copy.exists && copy.isHittable) { app.swipeUp(); usleep(500_000) }
        line("copy item \(copy.exists ? "\(copy.frame) \(copy.label)" : "not there")")
        guard copy.exists else { shot("copy-2-not-there"); return }
        copy.tap(); sleep(1); shot("copy-2-copied")
        line("copy after tap: \(copy.exists ? copy.label : "gone") pasteboard: \(UIPasteboard.general.string ?? "nil")")
    }

    /// #6850: Always Show Video Tags on, a video playing and the controls left to hide: are the tags still in the corner?
    @MainActor func testTagsAlways() {
        let app = XCUIApplication()
        app.launchArguments = ["-qaSection", "home", "-qaSubscription", "http://127.0.0.1:8777/home.json", "-qaPlay", "ok1:1",
                               "-player.tagsAlways", "YES", "-player.showsTags", "YES"] + common
        app.launch(); sleep(30); uncover(app)
        XCUIDevice.shared.orientation = .landscapeLeft; sleep(3)
        app.coordinate(withNormalizedOffset: CGVector(dx: 0.5, dy: 0.5)).tap(); sleep(2); shot("tags-0-controls")
        sleep(8); shot("tags-1-controls-hidden")
        XCUIDevice.shared.orientation = .portrait
    }
}
