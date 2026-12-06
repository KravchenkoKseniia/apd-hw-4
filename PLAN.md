# Plan — Catinder (HW4)

## 1. Intent

An iOS app with two screens. **Discovery** shows one cat from the fixture service, and **Favorites** shows the saved cats. The goal is to meet every requirement in `TASKS_AND_GRADES.md` for all 12 base points, plus the breed-filter bonus for +4. Grading is automatic: staff XCUITests find elements by their exact accessibility identifiers. So the priority is exact identifiers, values and behavior, not visual styling.

### Goals
- Pass all base and bonus grading categories.
- Keep logic separate from UI, so it can be unit-tested without a simulator or fixture delays.
- Ship our own unit and UI tests, including failure and persistence cases.

### Non-goals
- Networking, a real cat API, or downloading images.
- Animations, elaborate styling, an iPad layout, or localization.

### Anti-goals (failure even if it "works")
- Editing `Catinder/Fixtures.swift` (values, delays or interfaces).
- Hard-coding responses in the UI instead of calling `FixtureCatService`.
- Removing or disconnecting the `CatinderUITests` target, or creating an `HW4GradingTests` file or class.
- Erasing favorites on a normal relaunch (without `CATINDER_RESET=1`).
- Running two requests at once.

## 2. Constraints

- `Catinder.xcodeproj` and the `Catinder` scheme stay as they are.
- `CatService`, `Cat` and `FixtureCatService` are used as provided. `FixtureCatService` is `@MainActor`.
- Every launch with a scenario creates a **new** `FixtureCatService` instance.

## 3. Approaches considered

| Approach | Pros | Cons |
|---|---|---|
| A. Classic MVC (logic in view controllers) | fewest files | logic is hard to unit-test |
| **B. Lightweight MVVM — chosen** | logic is testable with a fake service; the bonus is one extra property | a few more files |
| C. MVVM + Coordinator + Combine | "grown-up" architecture | overkill for two screens; earns no points |

I chose **B**. For the framework we also compared SwiftUI and UIKit and chose **UIKit**: the starter already uses it, and `UITabBarController` reliably exposes tab identifiers and the "selected" state to XCUITest.

## 4. Architecture

```
Catinder/
  Fixtures.swift                    (starter; stays at this path)
  App/
    CatinderApp.swift               (starter)
    SceneDelegate.swift             wires dependencies, builds the UITabBarController
    AppConfiguration.swift          reads CATINDER_SCENARIO / CATINDER_RESET
  Models/
    BreedFilter.swift               all/tabby/siamese enum
  Storage/
    FavoritesStore.swift            favorites + UserDefaults persistence
    BreedFilterStore.swift          persisted filter selection
  Features/
    Discovery/
      DiscoveryViewModel.swift      Discovery state, talks to CatService
      DiscoveryViewController.swift
    Favorites/
      FavoritesViewController.swift
      FavoriteCell.swift
CatinderTests/
  StarterTests.swift  App/  Storage/  Discovery/  Support/ (StubCatService)
CatinderUITests/
  StarterUITests.swift, CatinderAppUITests.swift   (flat: the grader adds HW4GradingTests.swift here)
```

### AppConfiguration
- `scenario = ProcessInfo.processInfo.environment["CATINDER_SCENARIO"]`.
- `makeService()` returns `FixtureCatService(failFirst: scenario == "fail-first")`. `success`, `loading` and a launch with no scenario all use `failFirst: false`, so the app works offline with no environment variables.
- `shouldReset = environment["CATINDER_RESET"] == "1"`.

### SceneDelegate
1. Creates `UserDefaults.standard`, `FavoritesStore` and `BreedFilterStore`.
2. If `shouldReset` is set, clears favorites and resets the filter to `all` **before** building any UI.
3. Creates a single `CatService` and the `DiscoveryViewModel`.
4. Builds a `UITabBarController` with tabs `[Discovery, Favorites]` and `selectedIndex = 0`.
   - `tabBarItem.accessibilityIdentifier`: `nav.discovery` / `nav.favorites`.
   - Each tab is wrapped in a `UINavigationController` for its title.

### FavoritesStore (`@MainActor final class`)
- `private(set) var cats: [Cat]`, in insertion order.
- `add(_ cat:)` appends the cat if its `id` is not already saved, and otherwise does nothing (idempotent).
- `remove(id:)` deletes the cat. Saving it again appends it to the end.
- `contains(id:)` and `reset()`.
- After every change it writes `[Cat]` as JSON (`Cat` is already `Codable`) to `UserDefaults` under the key `favorites.v1`, then notifies subscribers (an array of `onChange` closures).
- Its initializer takes a `UserDefaults`, so tests can use `UserDefaults(suiteName:)`.
- It persists full cat data (id, breedID, breedName, imageName), not just IDs: the Favorites screen needs it after a relaunch.

### BreedFilter
- `enum BreedFilter: String, CaseIterable { case all, tabby, siamese }`, whose `breedID` is `nil`, `"tabby"` or `"siamese"`.
- `BreedFilterStore` saves the `rawValue` in `UserDefaults` under the key `breedFilter.v1`. It defaults to `all`, and `reset()` restores `all`.

### DiscoveryViewModel (`@MainActor final class`)
```swift
enum State { case idle, loading, loaded(Cat), failed }
```
- Properties: `state`, `filter`, `onStateChange: ((State) -> Void)?`.
- Dependencies: `CatService`, `FavoritesStore`, `BreedFilterStore`.
- `start()` makes the first request with the active (persisted) filter. It is called from `viewDidLoad`.
- `next()` and `retry()` call `service.nextCat(breedID: filter.breedID)` on the **same** service instance.
- `select(_ filter:)` persists the filter at once and makes a request with it, even when that filter is already selected. If a request is already in flight, no second request starts: that result is discarded when it arrives, and one new request with the current filter follows.
- `favoriteCurrent()` calls `favorites.add(cat)` when the state is `loaded`.
- Concurrent requests are blocked: while `state == .loading`, new calls are ignored. This backs up the disabled buttons at the model level.
- Derived flags for the UI: `canRequest` (any state except `loading`) and `canFavorite` (`loaded` only).

## 5. UI and accessibility

### Discovery
```
┌──────────────────────────────┐
│ [All] [Tabby] [Siamese]      │  breed.all / breed.tabby / breed.siamese
│ Filter: all                  │  breed.selection (value = all|tabby|siamese)
│         🐈 (cat.fill)        │  cat.image
│            Milo              │  cat.name (value = "milo")
│           Tabby              │
│   [ ♥ Favorite ]  [ Next → ] │  cat.favorite / cat.next
├──────────────────────────────┤
│  Discovery  |  Favorites     │  nav.discovery / nav.favorites
└──────────────────────────────┘
```

| State | Visible | Buttons |
|---|---|---|
| loading | `cat.loading` (UIActivityIndicatorView); `cat.image`, `cat.name`, `cat.error`, `cat.retry`, `cat.next` and `cat.favorite` are hidden (`isHidden = true`) | next, favorite and retry disabled; filters stay enabled |
| loaded | `cat.image` (`UIImage(systemName: cat.imageName)`), `cat.name`, `cat.next`, `cat.favorite` | next, favorite and filters enabled |
| failed | `cat.error` (message), `cat.retry`, `cat.next`; `cat.favorite` hidden | retry, next and filters enabled |

Next and favorite are **hidden**, not only disabled, while loading: XCUITest reports a visible disabled `UIButton` as hittable, and the grader asserts they are not hittable. This was verified by experiment: with the buttons visible but disabled, `testLoadingHidesCatAndBlocksActions` fails on `cat.next`.

- `cat.name` is a `UILabel` with text `cat.id.capitalized` and `accessibilityValue = cat.id`. The breed is shown in a separate label.
- `cat.favorite` stays enabled after saving, because the test checks re-adding.
- `breed.selection` is a `UILabel` with `accessibilityValue = filter.rawValue`. The three filters are separate `UIButton`s, because `UISegmentedControl` segments are hard to give identifiers.
- Tab bar items are always available, including during the 30-second load.
- Switching tabs does not start a request: the view controller stays alive in the tab bar, and `start()` runs only in `viewDidLoad`.

### Favorites
- A `UITableView` of `FavoriteCell`s. Each row shows the image, a name-and-breed label and a **Remove** button.
  - Name label: `accessibilityIdentifier = "favorite.<id>"`, `accessibilityValue = id`.
  - Button: `accessibilityIdentifier = "favorite.remove.<id>"`.
  - The cell itself is **not** an accessibility element; otherwise XCUITest could not see the button inside.
  - Row selection is disabled.
- When the list is empty, the table is hidden and a `favorites.empty` label ("No favorites yet") is shown.
- The screen subscribes to `FavoritesStore.onChange` and reloads in `viewWillAppear`.

## 6. Testing

### Unit (`CatinderTests`)
- `StubCatService` returns a scripted list of results or errors with no delay. A controllable variant waits for a signal, to verify the one-request-at-a-time rule.
- Every `@MainActor` test method is `async`; `setUp()` / `tearDown()` stay synchronous and non-isolated, and stores are `@MainActor lazy` properties. On CI (Xcode 26.3, iOS 26.2), destroying a `@MainActor` object inside a *synchronous* test crashed the test host with `malloc: pointer being freed was not allocated`. The same code inside `async` tests never crashed.
- **DiscoveryViewModel**:
  - `start()` goes `loading` → `loaded(milo)`;
  - a failure gives `failed`, and `retry` gives `loaded`;
  - `next()` during `loading` is ignored, so the service is called once;
  - the filter is passed as `breedID`; `select` persists the choice.
- **FavoritesStore**:
  - re-adding leaves the contents unchanged (idempotent);
  - order matches insertion; after remove and re-add, the cat is last;
  - a new instance on the same `UserDefaults` sees the same data (persistence);
  - `reset()` clears the list.
- **BreedFilterStore**: persistence and reset.
- Fixture check through `FixtureCatService`: Tabby yields milo, leo, milo; Siamese yields luna, luna.

### UI (`CatinderUITests`, file `CatinderAppUITests.swift`; the name `HW4GradingTests` is reserved)
- `success`: loading is visible first, then milo; next shows luna, leo, milo.
- `loading`: `cat.loading` is visible; next and favorite are not hittable; tabs are hittable.
- `fail-first`: `cat.error` and `cat.retry` appear; retry shows milo.
- Favorites:
  - empty at first;
  - add, and re-add;
  - insertion order;
  - remove;
  - returning to Discovery does not change the cat.
- Persistence:
  - add two cats and relaunch without reset: both are still there;
  - remove one and relaunch: it does not come back.
- Bonus:
  - selecting filters and the `breed.selection` value;
  - Tabby yields milo, leo, milo;
  - the filter survives a relaunch, and reset restores `all`.

## 7. Milestones

1. **Model and stores:** `AppConfiguration`, `FavoritesStore`, `BreedFilter(Store)`, `DiscoveryViewModel` + unit tests.
2. **Discovery UI:** layout, state rendering, identifiers; replace the placeholder in `SceneDelegate` with the tab bar.
3. **Favorites UI:** table, cell, empty state, remove.
4. **Persistence and reset:** verify across relaunches.
5. **Bonus:** filter buttons, `breed.selection`, persisted filter.
6. **UI tests and the run** of the `README.md` command; fill in `AGENT_WORKLOG.md`; push and check CI; submit URL + SHA.

## 8. Acceptance criteria

- The `xcodebuild ... test` command from `README.md` passes locally, and CI is green.
- Every row of the grading table in `TASKS_AND_GRADES.md` is covered by one of our UI tests, and all of those tests pass.
- `Fixtures.swift` is unchanged from the starter (`git diff` is empty).
- No `HW4GradingTests` file or class exists; the `CatinderUITests` target is in place.
- `PLAN.md` and `AGENT_WORKLOG.md` have meaningful content.

## 9. Decisions made during planning (open to revision)

- Next is also enabled in the error state. The spec only requires retry, but next does no harm.
- Filter buttons stay enabled while loading. A tap persists the choice and updates `breed.selection` at once, then reloads after the in-flight request, so there is still one request at a time. (Originally they were disabled. The final review showed that a disabled button is still "hittable", so a grader tap during loading would have been silently lost.)
- Tapping the already-selected filter still makes a request.
- The cat's name is shown as `id.capitalized` (`Cat` has no name field).
- `UserDefaults` keys carry a `.v1` suffix in case the format changes later.
