# Agent worklog

Agent: Claude Code (model Claude Opus 5.5).

## 2026-12-06 — understanding the assignment and planning

**Prompts:**
1. "Let's build the plan together and discuss it before writing anything."

**What the agent did:** read `README.md`, `TASKS_AND_GRADES.md`, `SUBMISSION.md` and the starter code. Explained the requirements and grading categories. Wrote the design into `PLAN.md`.

**Decisions (made by me):**
- Framework: **UIKit**, not SwiftUI. The agent recommended SwiftUI, but I chose UIKit; a point in its favor is that `UITabBarController` reliably exposes tab identifiers and the "selected" state.
- Architecture: **lightweight MVVM** (ViewModel + FavoritesStore + AppConfiguration), rather than MVC or Coordinator + Combine.
- The design lives in `PLAN.md`.

**Verification:** no code yet. The plan was checked against every row of the grading table.

## 2026-12-06 — implementation

**Prompts:** "Write the implementation plan", then "Native, no commits for now; I will review each task in turn", then per task "move on to task N". Mid-way requests: "make the Favorite button react" and "split the files into folders".

**What the agent did:** wrote an 8-task implementation plan and implemented it in TDD. All app and test code in this repository was written by the agent; every test was run and watched failing before the implementation existed, then passing.

| Task | Result |
|---|---|
| 1 `FavoritesStore` | insertion order, idempotent add, `UserDefaults` JSON persistence; 9 unit tests |
| 2 `BreedFilter` + store | persisted filter, falls back to `all`; 5 unit tests |
| 3 `AppConfiguration` | `CATINDER_SCENARIO` / `CATINDER_RESET`, new fixture service per launch; 4 unit tests |
| 4 `DiscoveryViewModel` | loading/loaded/failed, one request in flight, filter, favorites; 16 unit tests with a stub service |
| 5 Discovery + tab bar | 6 UI tests (loading, next cycle, fail-first + retry, tab switch during load) |
| 6 Favorites + persistence | 8 UI tests (empty, order, idempotent, remove/re-add, relaunch, reset); "Saved" button state |
| 7 Breed filter (bonus) | 4 UI tests (selection value, tabby/siamese cycles, persisted filter, favorites untouched) |
| 8 Verification | guardrail checks and a clean full run |

**Reviews and decisions (mine):**
- I reviewed each task before the next one started.
- I asked for the Favorite button to show a "Saved" state and for the files to be grouped into `App/`, `Models/`, `Storage/`, `Features/`.


**Notable finding:** an experiment confirmed that XCUITest reports a *visible but disabled* button as hittable. So `cat.next` and `cat.favorite` are hidden, not only disabled, while a request is pending. This is recorded in `PLAN.md` §5.

**Final review:** a separate reviewer agent read the whole change against the spec. Its main finding was that breed filter taps were silently dropped while a request was loading. The buttons were disabled then, and a disabled button is still "hittable" for XCUITest, so a grader tap could have been lost. Fixed test-first: a tap now persists the filter and updates `breed.selection` at once, then reloads after the in-flight request (still one request at a time). Added 1 unit test and 2 UI tests, plus a tab-bar query check. I then asked for the comments the agent had added to the code to be removed.

**Verification:** after uninstalling the app and deleting derived data, the `README.md` test command (iPhone 17, iOS 26.5 simulator, Xcode 27.2 locally) passed 54/54 tests. After the review fix and comment removal, the full suite passes 57/57: 36 unit and 21 UI. `Fixtures.swift` is identical to the starter, no `HW4GradingTests` name exists, and the app code contains no network calls.

## 2026-12-06 — CI failure and fix

**Prompts:** "check whether CI passed", then I pasted `Catinder(6378,…) malloc: *** error for object 0x262543f40: pointer being freed was not allocated` from the CI log, then "make the change, I will push to main myself + update the md files".

**What happened:** CI on commit `f597109` (Xcode 26.3, iOS 26.2 simulator) failed. All 21 UI tests passed. The unit-test host app crashed with the `malloc` error above, always at the same address, and only in `BreedFilterTests`, `FavoritesStoreTests` and `DiscoveryViewModelTests`. Locally (Xcode 27.2, iOS 26.5) the error never appeared.

**Diagnosis (agent):** only the crashing classes were `@MainActor` and overrode XCTest's `setUp() async` / `tearDown() async`. `AppConfigurationTests` and `StarterTests` do neither, and they never crashed. The likely cause is an actor-isolation mismatch between those overrides and the non-isolated XCTest base methods under the Swift 6.2 toolchain. This has not been proven locally: the CI toolchain is not available here.

**Fix:** the three classes now use synchronous, non-isolated `setUp()` / `tearDown()`. `@MainActor` moved to each test method and to `lazy` store properties. Test bodies are unchanged; 57/57 tests pass locally. The next CI run confirms or refutes the diagnosis.

## 2026-12-06 — CI failure, second attempt

**Prompt:** "pushed, check CI".

**Result of the first fix:** CI on `2e48951` failed again. The **same 7 unit tests** crashed with the same address, so the `setUp() async` / `tearDown() async` hypothesis was **wrong**.

**New diagnosis (agent), from both CI logs:** the 7 crashing tests are exactly the synchronous tests that create a `@MainActor` object (`FavoritesStore`, `BreedFilterStore` or `DiscoveryViewModel`) and let it be destroyed inside the test. That's a temporary like `BreedFilterStore(defaults:).current`, a second store instance, or `makeViewModel().state`. Synchronous tests that keep the store alive passed. All 17 `async` view-model tests passed, even though their objects are destroyed inside the test too. The constant freed address points to a static runtime object, which suggests an iOS 26.2 runtime problem with releasing actor-isolated objects outside an async context. The app itself does not destroy these objects, and all UI tests passed on CI.

**Fix:** every `@MainActor` test method in the three classes is now `async`; test bodies are unchanged. 57/57 tests pass locally; only CI can confirm the fix, because the crash never reproduced locally (Xcode 27.2, iOS 26.5).
