:::header

# LUCA

A lightweight, testable architecture for SwiftUI and Observation.

[GitHub](https://github.com/Kyome22/LUCA) · [Claude Code skills](https://github.com/Kyome22/LUCA-Skills) · [日本語](./ja/)

Matches LUCA {{version}}

:::

~ | Layer | Responsibility |
~ | :--- | :--- |
~ | [UserInterface](#user-interface) | Shows state and turns user input into actions |
~ | [Model](#model) | Holds business logic and screen state |
~ | [DataSource](#data-source) | Reads and writes data, and isolates side effects |

LUCA stands for **L**ayered, **U**nidirectional Data Flow, **C**omposable **A**rchitecture. An app is split into three modules, events travel in one direction, and every screen can be covered by unit tests. The `luca` command generates a working Xcode project in this shape.

Every template file on this page is read from the LUCA repository when the page is published, so the code here is the code `luca` generates.

## Quick start {#quick-start}

Install with Homebrew:

```sh
brew tap kyome22/tap
brew install luca
```

Then create a project and open it:

```sh
mkdir MyApp && cd MyApp
luca --name MyApp --organization-id com.example --platform iOS
open MyApp.xcodeproj
```

| Option | Meaning |
| :--- | :--- |
| `-n`, `--name` | Project name |
| `-o`, `--organization-id` | Organization identifier, such as `com.example` |
| `--platform` | `iOS` (default) or `macOS` |
| `-p`, `--path` | Directory to create the project in. Defaults to the current directory |

The generated project targets iOS {{ios}}+ or macOS {{macos}}+ and needs Swift {{swift}}+ and Xcode 26.0+. XcodeGen is built into `luca`, so you don't need to install it.

:::details Run from source with Swift Package Manager

```sh
git clone https://github.com/Kyome22/LUCA.git
cd LUCA
swift run luca --name MyApp --organization-id com.example --path /path/to/MyApp
```

:::

## Why LUCA {#why}

[The Composable Architecture](https://github.com/pointfreeco/swift-composable-architecture) (TCA) is an excellent choice once an app's requirements have settled. I used it in production for over a year and valued its consistency and testability. Early in a product's life, though, features are built and thrown away quickly. There, TCA's strict rules could turn a few minutes of plain Swift into hours of work.

LUCA keeps the parts of TCA I didn't want to lose and drops the framework. It is a set of conventions plus a few short files you own.

| Goal | How LUCA gets there |
| :--- | :--- |
| Maintainability | Each layer has one job, so a change stays in one place |
| Testability | Side effects sit behind replaceable clients |
| Scalability | Stores nest, so a new feature barely touches existing code |
| Type safety | Actions and navigation paths are enums |
| SwiftUI fit | Views stay ordinary SwiftUI views |

The only package dependencies are Apple's own `swift-async-algorithms` and `swift-log`.

## Overview {#overview}

### Data flow {#data-flow}

A view never changes app state by calling methods one by one. It sends an action to its store, and the store decides what happens.

```text
View
 │  user input or lifecycle event
 ▼
store.send(.someAction)
 │
 ├─▶ reduce(.someAction)   1. update the store's own state
 │        └─▶ View redraws through Observation
 │
 └─▶ action(.someAction)   2. tell the parent store, if any
```

### Modules {#modules}

Each layer is a module in a local Swift package. `UserInterface` depends on `Model` and `DataSource`, and `Model` depends on `DataSource`. Nothing depends on `UserInterface`.

| Module | Directory | Contents |
| :--- | :--- | :--- |
| UserInterface | Scenes | Scenes used by the app |
| ^^ | Views | Views shown in scenes |
| ^^ | Resources | String and asset catalogs. Add this directory when you need it |
| Model | Stores | Screen state and event handling |
| ^^ | Services | Stateless logic shared by stores |
| ^^ | AppDependencies.swift | The set of clients injected into stores |
| ^^ | Composable.swift | The protocol every store conforms to |
| DataSource | Dependencies | Clients that wrap side effects |
| ^^ | Entities | Data types, including `AppState` |
| ^^ | Repositories | The only place data is read and written |

### Generated project {#generated-project}

This is everything `luca` creates for iOS.

{{tree}}

:::details LocalPackage/Package.swift

{{template LocalPackage/Package.swift}}

:::

## DataSource {#data-source}

This layer isolates everything your tests can't control.

### Dependency clients {#dependency-clients}

All clients conform to one small protocol. `liveValue` is for the running app and `testValue` is a harmless stand-in.

{{template LocalPackage/Sources/DataSource/DependencyClient.swift}}

A client is a struct of closures, each wrapping a single system call.

{{template LocalPackage/Sources/DataSource/Dependencies/UserDefaultsClient.swift}}

Wrap APIs whose side effects are outside your control, such as `FileManager.default.moveItem(at:to:)`, `UserDefaults.standard.set(_:forKey:)`, and `NSWorkspace.shared.open(_:)`. Third-party SDKs often belong here too.

**Rules**

- Keep the original API's names and arguments.
- Add no logic. Parsing, filtering, and fallbacks belong in the code that calls the client, where tests can reach them.
- When wrapping an instance method, take the instance as the first argument.

{{example LocalPackage/Sources/DataSource/Dependencies/DataClient.swift}}

### Entities {#entities}

Entities are plain structs and enums. Conform them to `Sendable`, `Equatable`, `Codable`, and so on as needed, and keep business logic out of them.

### Repositories {#repositories}

A repository receives clients and exposes typed properties or functions. Read and write data only through repositories.

{{template LocalPackage/Sources/DataSource/Repositories/UserDefaultsRepository.swift}}

Keys are declared once, as an extension of `String`.

{{template LocalPackage/Sources/DataSource/Extensions/String+Extension.swift}}

:::details Debug switches used by the repository

The generated scheme has two environment variables, both off by default. `RESET_USER_DEFAULTS` clears saved values at launch, and `SHOW_ALL_DATA` prints them.

{{template LocalPackage/Sources/DataSource/Extensions/ProcessInfo+Extension.swift}}

:::

### App state {#app-state}

`AppState` holds state that must last for the whole life of the app. State for a single screen belongs in its store.

{{template LocalPackage/Sources/DataSource/Entities/AppState.swift}}

`AppStateClient` guards it with a lock. The whole body of `withLock` runs while the lock is held, so reading, changing, and writing back is one atomic step.

{{template LocalPackage/Sources/DataSource/Dependencies/AppStateClient.swift}}

**Rules**

- Never call `withLock` or `send` inside a `withLock` body. The lock is not recursive.
- In app code, push stream values with `appStateClient.send`, not by calling `send` on the bundle yourself.

### Observing shared state {#observing-state}

When several stores need to react to the same value, declare it in `AppState` as an `AsyncStreamBundle`. It can be observed by many subscribers and remembers the latest value.

{{template LocalPackage/Sources/DataSource/Entities/AsyncStreamBundle.swift}}

New subscribers don't receive past values. Read `latestValue` first, then start listening, as [ContentStore](#stores) does below.

## Model {#model}

This layer decides what the app does. It is the layer you test.

### App dependencies {#app-dependencies}

`AppDependencies` gathers every client and is available to scenes through the SwiftUI environment. Tests build their own copy with `testDependencies`, replacing only the clients they care about.

{{template LocalPackage/Sources/Model/AppDependencies.swift}}

### Services {#services}

A service holds logic that more than one store may need. It has no state of its own: pass values in as arguments, or go through `AppStateClient`.

{{template LocalPackage/Sources/Model/Services/CounterService.swift}}

**Rules**

- Take `AppDependencies` in `init`, then build the clients and repositories you need from it.
- Use a `struct`. Choose an `actor` only when you need one.
- Never depend on another service, `LogService` included. Move shared conversions to an entity and shared data access to a repository, and let the store or `AppDelegate` call services in order.
- Report failures with `throws` so the caller can log them. For work that nobody waits on, such as polling, send the error to an `AppState` stream that `AppDelegate` passes to `LogService`.

:::details LogService: logging with swift-log

{{template LocalPackage/Sources/Model/Services/LogService.swift}}

Log messages are enums in `DataSource`, so every event is listed in one place.

{{template LocalPackage/Sources/DataSource/Entities/Events/NoticeEvent.swift}}

:::

### Composable {#composable}

Every store conforms to `Composable`. `send` first runs the store's own `reduce`, then passes the same action to the parent.

{{template LocalPackage/Sources/Model/Composable.swift}}

### Stores {#stores}

A store owns the state of one screen and handles its events. This one loads values, observes the shared counter, and saves a setting.

{{template LocalPackage/Sources/Model/Stores/ContentStore.swift}}

**Rules**

- Make every piece of state an `init` parameter, so tests and previews can start from any state.
- Put default values on the `init` parameters, not on the properties.
- Start subscriptions in `viewAppeared` and cancel them in `viewDisappeared`.

### Naming actions {#naming-actions}

Name an action after what happened: subject first, past tense. Don't name it after the SwiftUI modifier that sent it.

| Event | Pattern | Example |
| :--- | :--- | :--- |
| View lifecycle | `viewAppeared`, `viewDisappeared` | `viewAppeared(String)` |
| Button | `…ButtonTapped` | `saveButtonTapped` |
| Toggle | `…ToggleSwitched` | `isEnabledToggleSwitched(Bool)` |
| Picker | `…PickerSelected` | `themePickerSelected(Theme)` |
| Value change | `…Changed` | `sortOrderChanged(SortOrder)` |
| Gesture or drop | `…Tapped`, `…Moved`, `…Dropped` | `filesDropped([URL])` |
| Async result | `…Response` | `fetchImageResponse(Result<Data, any Error>)` |

### App delegate {#app-delegate}

App launch is handled here, in `Model`, which keeps `UserInterface` purely declarative.

{{template LocalPackage/Sources/Model/AppDelegate.swift iOS}}

:::details The macOS version

{{template LocalPackage/Sources/Model/AppDelegate.swift macOS}}

:::

## UserInterface {#user-interface}

This layer shows what the store holds and reports what the user did. Images and localized strings live only here.

### Views {#views}

A view has one store, always named `store`. Buttons send actions from a `Task` because `send` is asynchronous.

{{template LocalPackage/Sources/UserInterface/Views/ContentView.swift}}

`@StateObject` creates the store only once, even when the scene is evaluated again. The empty `ObservableObject` conformance makes that possible, while updates still come from Observation.

### Bindings that send actions {#bindings}

For a control such as `Toggle`, use this `Binding` initializer to send an action when the user changes the value. Unlike `onChange`, it isn't triggered when the store itself updates the value.

{{template LocalPackage/Sources/UserInterface/Extensions/Binding+Extension.swift}}

### Scenes {#scenes}

A scene takes `AppDependencies` from the environment and gives it to the root store.

{{template LocalPackage/Sources/UserInterface/Scenes/ContentScene.swift}}

### App entry point {#entry-point}

The app target contains only the entry point. Everything else lives in the local package.

{{template ProjectName/ProjectNameApp.swift}}

## Testing {#testing}

Services and stores hold the app's behavior, so unit tests for those two cover most of it. LUCA uses Swift Testing.

### Testing a service {#testing-services}

Pass in a lock you own as the app state, call the service, then look at the state.

{{template LocalPackage/Tests/ModelTests/ServiceTests/CounterServiceTests.swift}}

### Testing a store {#testing-stores}

Replace the clients you need, send actions, and check the result. Values from a stream arrive a moment later, so wait for them with `waitUntil`.

{{template LocalPackage/Tests/ModelTests/StoreTests/ContentStoreTests.swift}}

:::details WaitUntil.swift

{{template LocalPackage/Tests/ModelTests/WaitUntil.swift}}

:::

### Testing messages to the parent {#testing-delegation}

Some stores send a further action from inside `reduce`. `TestStore` records those, and `receive` checks that one arrived. The store being tested is `EditorStore`, from [the next section](#parent-child).

{{example LocalPackage/Tests/ModelTests/StoreTests/EditorStoreTests.swift}}

:::details TestStore.swift

{{template LocalPackage/Tests/ModelTests/TestStore.swift}}

:::

## Composing screens {#composing}

These examples aren't part of the generated project. You can copy them into it as they are.

### Parent and child stores {#parent-child}

A child reports every action to its parent through the `action` closure. Here the editor announces the text to save and knows nothing about who uses it.

{{example LocalPackage/Sources/Model/Stores/EditorStore.swift}}

The parent wraps the child's actions in a case of its own and reacts to the ones it cares about. It keeps `AppDependencies` so it can create the child itself. Don't pass `AppDependencies` through an action.

{{example LocalPackage/Sources/Model/Stores/NoteStore.swift}}

The view shows the child whenever it exists.

{{example LocalPackage/Sources/UserInterface/Views/NoteView.swift}}

### Navigation {#navigation}

Define the possible destinations as a `Path` enum whose cases carry stores. Add one case per destination, and the compiler points out every place that has to handle it.

{{example LocalPackage/Sources/DataSource/Entities/Note.swift}}

{{example LocalPackage/Sources/Model/Stores/HomeStore.swift}}

The list owns the notes, so `HomeStore` also listens for `textSaved`, which reaches it through `NoteStore`. The action carries the note's `id`, so the store knows which note to update.

{{example LocalPackage/Sources/UserInterface/Views/HomeView.swift}}

A test can walk the same path as the user: open a note, edit it, and save.

{{example LocalPackage/Tests/ModelTests/StoreTests/HomeStoreTests.swift}}

## Claude Code skills {#skills}

[LUCA-Skills](https://github.com/Kyome22/LUCA-Skills) teaches Claude Code to work in this architecture.

| Command | What it does |
| :--- | :--- |
| `/luca-setup` | Creates a new project with `luca` |
| `/luca-arch` | Answers questions about the architecture |
| `/luca-impl` | Implements a feature across all three layers |
| `/luca-test` | Writes unit tests for services and stores |

## Apps built with LUCA {#apps}

- [RunCat Neo](https://github.com/runcat-dev/RunCatNeo), a running cat animation for the macOS menu bar
- [Telescopure](https://github.com/Kyome22/Telescopure), a minimal web browser for iOS
- [ShiftWindow](https://github.com/Kyome22/ShiftWindow), a window manager for macOS

:::footer

Made by [Kyome22](https://github.com/Kyome22). Found a mistake? [Open an issue](https://github.com/Kyome22/LUCA/issues). Rendered with [lobster.js](https://hacknock.github.io/lobsterjs/).

:::
