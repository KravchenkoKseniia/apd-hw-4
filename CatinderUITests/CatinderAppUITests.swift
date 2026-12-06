import XCTest

final class CatinderAppUITests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    @discardableResult
    func launch(_ scenario: String, reset: Bool = true) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment["CATINDER_SCENARIO"] = scenario
        if reset {
            app.launchEnvironment["CATINDER_RESET"] = "1"
        }
        app.launch()
        return app
    }

    func waitUntil(
        _ description: String,
        timeout: TimeInterval = 5,
        file: StaticString = #filePath,
        line: UInt = #line,
        _ condition: @escaping () -> Bool
    ) {
        let predicate = NSPredicate { _, _ in condition() }
        let expectation = XCTNSPredicateExpectation(predicate: predicate, object: nil)
        if XCTWaiter().wait(for: [expectation], timeout: timeout) != .completed {
            XCTFail("Timed out waiting for \(description)", file: file, line: line)
        }
    }

    func waitForCat(
        _ app: XCUIApplication,
        id: String,
        timeout: TimeInterval = 5,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let name = app.staticTexts["cat.name"]
        waitUntil("cat.name == \(id)", timeout: timeout, file: file, line: line) {
            name.exists && (name.value as? String) == id
        }
    }

    func testDiscoveryIsInitiallySelected() {
        let app = launch("success")
        let discovery = app.buttons["nav.discovery"]
        XCTAssertTrue(discovery.waitForExistence(timeout: 5))
        XCTAssertTrue(discovery.isSelected)
        XCTAssertTrue(discovery.isHittable)
        XCTAssertTrue(app.buttons["nav.favorites"].isHittable)
        XCTAssertTrue(app.tabBars.buttons["nav.discovery"].isSelected, "also reachable through the tab bar query")
        XCTAssertFalse(app.tabBars.buttons["nav.favorites"].isSelected)
    }

    func testFirstCatShowsImageAndName() {
        let app = launch("success")
        waitForCat(app, id: "milo")
        XCTAssertTrue(app.images["cat.image"].exists)
        XCTAssertFalse(app.activityIndicators["cat.loading"].exists)
        XCTAssertTrue(app.buttons["cat.next"].isHittable)
        XCTAssertTrue(app.buttons["cat.favorite"].isHittable)
    }

    func testLoadingHidesCatAndBlocksActions() {
        let app = launch("loading")
        XCTAssertTrue(app.activityIndicators["cat.loading"].waitForExistence(timeout: 5))
        XCTAssertFalse(app.images["cat.image"].exists)
        XCTAssertFalse(app.staticTexts["cat.name"].exists)
        XCTAssertFalse(app.buttons["cat.next"].isHittable)
        XCTAssertFalse(app.buttons["cat.favorite"].isHittable)
        XCTAssertFalse(app.buttons["cat.retry"].isHittable)
        XCTAssertTrue(app.buttons["nav.favorites"].isHittable)
        XCTAssertTrue(app.buttons["nav.discovery"].isHittable)
    }

    func testNextCycles() {
        let app = launch("success")
        waitForCat(app, id: "milo")
        for id in ["luna", "leo", "milo"] {
            app.buttons["cat.next"].tap()
            waitForCat(app, id: id)
        }
    }

    func testFailFirstThenRetry() {
        let app = launch("fail-first")
        XCTAssertTrue(app.staticTexts["cat.error"].waitForExistence(timeout: 5))
        XCTAssertTrue(app.buttons["cat.retry"].isHittable)
        XCTAssertFalse(app.staticTexts["cat.name"].exists)
        XCTAssertFalse(app.buttons["cat.favorite"].isHittable)
        app.buttons["cat.retry"].tap()
        waitForCat(app, id: "milo")
        XCTAssertFalse(app.staticTexts["cat.error"].exists)
    }

    func testTabSwitchDuringLoadDoesNotRequestAgain() {
        let app = launch("success")
        app.buttons["nav.favorites"].tap()
        app.buttons["nav.discovery"].tap()
        waitForCat(app, id: "milo")
        app.buttons["cat.next"].tap()
        waitForCat(app, id: "luna")
    }

    func favorite(_ app: XCUIApplication, id: String) -> XCUIElement {
        app.staticTexts["favorite.\(id)"]
    }

    func testFavoritesEmptyState() {
        let app = launch("success")
        app.buttons["nav.favorites"].tap()
        XCTAssertTrue(app.staticTexts["favorites.empty"].waitForExistence(timeout: 5))
    }

    func testFavoriteButtonShowsSavedState() {
        let app = launch("success")
        waitForCat(app, id: "milo")
        let button = app.buttons["cat.favorite"]
        XCTAssertEqual(button.label, "Favorite")
        button.tap()
        waitUntil("button shows Saved") { button.label == "Saved" }
        XCTAssertTrue(button.isHittable, "re-adding must stay possible")
        app.buttons["cat.next"].tap()
        waitForCat(app, id: "luna")
        XCTAssertEqual(button.label, "Favorite")
    }

    func testAddIsIdempotentAndOrdered() {
        let app = launch("success")
        waitForCat(app, id: "milo")
        app.buttons["cat.favorite"].tap()
        app.buttons["cat.favorite"].tap()
        app.buttons["cat.next"].tap()
        waitForCat(app, id: "luna")
        app.buttons["cat.favorite"].tap()

        app.buttons["nav.favorites"].tap()
        let milo = favorite(app, id: "milo")
        let luna = favorite(app, id: "luna")
        XCTAssertTrue(milo.waitForExistence(timeout: 5))
        XCTAssertTrue(luna.exists)
        XCTAssertEqual(milo.value as? String, "milo")
        XCTAssertEqual(luna.value as? String, "luna")
        XCTAssertEqual(app.staticTexts.matching(identifier: "favorite.milo").count, 1)
        XCTAssertLessThan(milo.frame.minY, luna.frame.minY)
        XCTAssertTrue(app.buttons["favorite.remove.milo"].isHittable)
        XCTAssertTrue(app.buttons["favorite.remove.luna"].isHittable)
        XCTAssertFalse(app.staticTexts["favorites.empty"].exists)
    }

    func testRemoveThenReaddAppends() {
        let app = launch("success")
        waitForCat(app, id: "milo")
        app.buttons["cat.favorite"].tap()
        app.buttons["cat.next"].tap()
        waitForCat(app, id: "luna")
        app.buttons["cat.favorite"].tap()

        app.buttons["nav.favorites"].tap()
        app.buttons["favorite.remove.milo"].tap()
        waitUntil("milo removed") { !self.favorite(app, id: "milo").exists }
        XCTAssertTrue(favorite(app, id: "luna").exists)

        app.buttons["nav.discovery"].tap()
        waitForCat(app, id: "luna")
        for id in ["leo", "milo"] {
            app.buttons["cat.next"].tap()
            waitForCat(app, id: id)
        }
        app.buttons["cat.favorite"].tap()

        app.buttons["nav.favorites"].tap()
        let milo = favorite(app, id: "milo")
        XCTAssertTrue(milo.waitForExistence(timeout: 5))
        XCTAssertLessThan(favorite(app, id: "luna").frame.minY, milo.frame.minY)
    }

    func testRemovingAllShowsEmptyState() {
        let app = launch("success")
        waitForCat(app, id: "milo")
        app.buttons["cat.favorite"].tap()
        app.buttons["nav.favorites"].tap()
        app.buttons["favorite.remove.milo"].tap()
        XCTAssertTrue(app.staticTexts["favorites.empty"].waitForExistence(timeout: 5))
    }

    func testNavigationPreservesDiscovery() {
        let app = launch("success")
        waitForCat(app, id: "milo")
        app.buttons["cat.favorite"].tap()
        app.buttons["nav.favorites"].tap()
        XCTAssertTrue(favorite(app, id: "milo").waitForExistence(timeout: 5))
        app.buttons["nav.discovery"].tap()
        waitForCat(app, id: "milo")
        XCTAssertFalse(app.activityIndicators["cat.loading"].exists)
        app.buttons["nav.favorites"].tap()
        XCTAssertTrue(favorite(app, id: "milo").waitForExistence(timeout: 5))
        XCTAssertEqual(app.staticTexts.matching(identifier: "favorite.milo").count, 1)
    }

    func testFavoritesSurviveRelaunch() {
        let first = launch("success")
        waitForCat(first, id: "milo")
        first.buttons["cat.favorite"].tap()
        first.buttons["cat.next"].tap()
        waitForCat(first, id: "luna")
        first.buttons["cat.favorite"].tap()
        first.terminate()

        let second = launch("success", reset: false)
        second.buttons["nav.favorites"].tap()
        XCTAssertTrue(favorite(second, id: "milo").waitForExistence(timeout: 5))
        XCTAssertTrue(favorite(second, id: "luna").exists)
        XCTAssertLessThan(favorite(second, id: "milo").frame.minY, favorite(second, id: "luna").frame.minY)
        second.buttons["favorite.remove.luna"].tap()
        waitUntil("luna removed") { !self.favorite(second, id: "luna").exists }
        second.terminate()

        let third = launch("success", reset: false)
        third.buttons["nav.favorites"].tap()
        XCTAssertTrue(favorite(third, id: "milo").waitForExistence(timeout: 5))
        XCTAssertFalse(favorite(third, id: "luna").exists)
    }

    func testResetClearsFavorites() {
        let first = launch("success")
        waitForCat(first, id: "milo")
        first.buttons["cat.favorite"].tap()
        first.terminate()

        let second = launch("success", reset: true)
        second.buttons["nav.favorites"].tap()
        XCTAssertTrue(second.staticTexts["favorites.empty"].waitForExistence(timeout: 5))
    }

    func waitForSelection(
        _ app: XCUIApplication,
        _ value: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        let selection = app.staticTexts["breed.selection"]
        waitUntil("breed.selection == \(value)", file: file, line: line) {
            selection.exists && (selection.value as? String) == value
        }
    }

    func testFilterSelectionValue() {
        let app = launch("success")
        waitForCat(app, id: "milo")
        waitForSelection(app, "all")
        for (button, value, firstCat) in [("breed.tabby", "tabby", "milo"), ("breed.siamese", "siamese", "luna"), ("breed.all", "all", "luna")] {
            app.buttons[button].tap()
            waitForSelection(app, value)
            waitForCat(app, id: firstCat)
        }
    }

    func testTabbyAndSiameseCycles() {
        let app = launch("success")
        waitForCat(app, id: "milo")
        app.buttons["cat.next"].tap()
        waitForCat(app, id: "luna")

        app.buttons["breed.tabby"].tap()
        waitForCat(app, id: "milo")
        for id in ["leo", "milo"] {
            app.buttons["cat.next"].tap()
            waitForCat(app, id: id)
        }

        app.buttons["breed.siamese"].tap()
        waitForCat(app, id: "luna")
        app.buttons["cat.next"].tap()
        waitForCat(app, id: "luna")
        waitForSelection(app, "siamese")
    }

    func testFilterSurvivesRelaunch() {
        let first = launch("success")
        waitForCat(first, id: "milo")
        first.buttons["breed.siamese"].tap()
        waitForCat(first, id: "luna")
        first.terminate()

        let second = launch("success", reset: false)
        waitForSelection(second, "siamese")
        waitForCat(second, id: "luna")
        second.terminate()

        let third = launch("success", reset: true)
        waitForSelection(third, "all")
        waitForCat(third, id: "milo")
    }

    func testFilterTapsDuringLoadingRegister() {
        let app = launch("success")
        app.buttons["breed.tabby"].tap()
        app.buttons["breed.siamese"].tap()
        waitForSelection(app, "siamese")
        waitForCat(app, id: "luna")
    }

    func testFilterTappedRightAfterLaunchPersists() {
        let first = launch("loading")
        XCTAssertTrue(first.activityIndicators["cat.loading"].waitForExistence(timeout: 5))
        first.buttons["breed.siamese"].tap()
        waitForSelection(first, "siamese")
        first.terminate()

        let second = launch("success", reset: false)
        waitForSelection(second, "siamese")
        waitForCat(second, id: "luna")
    }

    func testFilterKeepsFavorites() {
        let app = launch("success")
        waitForCat(app, id: "milo")
        app.buttons["cat.favorite"].tap()
        app.buttons["breed.siamese"].tap()
        waitForCat(app, id: "luna")
        app.buttons["cat.favorite"].tap()
        app.buttons["breed.tabby"].tap()
        waitForCat(app, id: "milo")

        app.buttons["nav.favorites"].tap()
        XCTAssertTrue(favorite(app, id: "milo").waitForExistence(timeout: 5))
        XCTAssertTrue(favorite(app, id: "luna").exists)
        app.buttons["favorite.remove.luna"].tap()
        waitUntil("luna removed") { !self.favorite(app, id: "luna").exists }
        XCTAssertTrue(favorite(app, id: "milo").exists)
    }
}
