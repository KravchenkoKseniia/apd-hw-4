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
