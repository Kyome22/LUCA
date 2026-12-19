:::header

# LUCA

SwiftUI と Observation のための、軽量でテストしやすいアーキテクチャ。

[GitHub](https://github.com/Kyome22/LUCA) · [Claude Code スキル](https://github.com/Kyome22/LUCA-Skills) · [English](../)

LUCA {{version}} 準拠

:::

~ | レイヤー | 役割 |
~ | :--- | :--- |
~ | [UserInterface](#user-interface) | 状態を表示し、ユーザーの操作を Action に変える |
~ | [Model](#model) | ビジネスロジックと画面の状態を持つ |
~ | [DataSource](#data-source) | データを読み書きし、副作用を隔離する |

LUCA（ルカ）は **L**ayered、**U**nidirectional Data Flow、**C**omposable、**A**rchitecture の頭文字です。アプリを 3 つのモジュールに分け、イベントを一方向に流し、どの画面も Unit Test で確かめられるようにします。`luca` コマンドを使うと、この構成で動く Xcode プロジェクトを生成できます。

このページに載せているテンプレートのコードは、公開時に LUCA のリポジトリから読み込んでいます。つまり、`luca` が生成するコードそのものです。

## クイックスタート {#quick-start}

Homebrew でインストールします。

```sh
brew tap kyome22/tap
brew install luca
```

プロジェクトを生成して開きます。

```sh
mkdir MyApp && cd MyApp
luca --name MyApp --organization-id com.example --platform iOS
open MyApp.xcodeproj
```

| オプション | 意味 |
| :--- | :--- |
| `-n`, `--name` | プロジェクト名 |
| `-o`, `--organization-id` | 組織の識別子（例: `com.example`） |
| `--platform` | `iOS`（デフォルト）または `macOS` |
| `-p`, `--path` | 生成先のディレクトリ。省略するとカレントディレクトリ |

生成されるプロジェクトの対象は iOS {{ios}} 以降または macOS {{macos}} 以降で、Swift {{swift}} 以降と Xcode 26.0 以降が必要です。XcodeGen は `luca` に組み込まれているので、別途インストールする必要はありません。

:::details Swift Package Manager でソースから実行する

```sh
git clone https://github.com/Kyome22/LUCA.git
cd LUCA
swift run luca --name MyApp --organization-id com.example --path /path/to/MyApp
```

:::

## なぜ LUCA を作ったか {#why}

[TCA（The Composable Architecture）](https://github.com/pointfreeco/swift-composable-architecture)は、要件が固まったアプリにはとても良い選択肢です。私も業務で 1 年以上使い、一貫した書き方とテストのしやすさに確かなメリットを感じました。一方で、立ち上げ期のアプリでは機能を作っては壊すことを素早く繰り返します。その段階では TCA の制約が強く、ピュアな Swift なら数分で書けることに数時間悩むこともありました。

そこで、TCA の手放したくない部分を残し、フレームワークへの依存をなくしたのが LUCA です。中身は規約と、自分のプロジェクトに置く短いファイルだけです。

| 目標 | 実現方法 |
| :--- | :--- |
| 保守性 | レイヤーごとに役割が 1 つなので、変更の影響が広がりにくい |
| テスト容易性 | 副作用を差し替え可能な Client の裏に置く |
| 拡張性 | Store を入れ子にできるので、機能を足しても既存のコードにほとんど触れない |
| 型安全性 | Action と画面遷移の Path を enum で表す |
| SwiftUI との親和性 | View は普通の SwiftUI の View のまま |

依存するパッケージは、Apple 製の `swift-async-algorithms` と `swift-log` だけです。

## 全体像 {#overview}

### データの流れ {#data-flow}

View は、メソッドを個別に呼んで状態を変えることをしません。Store に Action を送り、何をするかは Store が決めます。

```text
View
 │  ユーザーの操作やライフサイクルのイベント
 ▼
store.send(.someAction)
 │
 ├─▶ reduce(.someAction)   1. 自分の状態を更新する
 │        └─▶ Observation によって View が再描画される
 │
 └─▶ action(.someAction)   2. 親の Store がいれば伝える
```

### モジュール構成 {#modules}

各レイヤーは、ローカルの Swift Package に含まれるモジュールです。`UserInterface` は `Model` と `DataSource` に、`Model` は `DataSource` に依存します。`UserInterface` に依存するモジュールはありません。

| モジュール | ディレクトリ | 置くもの |
| :--- | :--- | :--- |
| UserInterface | Scenes | App で使う Scene |
| ^^ | Views | Scene に表示する View |
| ^^ | Resources | String Catalog や Asset Catalog。必要になったら追加する |
| Model | Stores | 画面の状態とイベント処理 |
| ^^ | Services | Store から使う、状態を持たないロジック |
| ^^ | AppDependencies.swift | Store に注入する Client の一式 |
| ^^ | Composable.swift | すべての Store が準拠するプロトコル |
| DataSource | Dependencies | 副作用を包む Client |
| ^^ | Entities | データ型。`AppState` もここに置く |
| ^^ | Repositories | データを読み書きする唯一の場所 |

### 生成されるプロジェクト {#generated-project}

iOS 向けに `luca` が生成するファイルのすべてです。

{{tree}}

:::details LocalPackage/Package.swift

{{template LocalPackage/Package.swift}}

:::

## DataSource {#data-source}

テストで制御できないものを、すべてこのレイヤーに隔離します。

### DependencyClient {#dependency-clients}

すべての Client は小さなプロトコルに準拠します。`liveValue` は実際のアプリ用、`testValue` は何も起こさないテスト用の値です。

{{template LocalPackage/Sources/DataSource/DependencyClient.swift}}

Client はクロージャを並べた struct で、各クロージャはシステムの API を 1 つだけ包みます。

{{template LocalPackage/Sources/DataSource/Dependencies/UserDefaultsClient.swift}}

包む対象は、`FileManager.default.moveItem(at:to:)`、`UserDefaults.standard.set(_:forKey:)`、`NSWorkspace.shared.open(_:)` のように、副作用が自分の管理下にない API です。サードパーティーの SDK も、多くの場合ここに含まれます。

**ルール**

- 元の API の名前と引数を変えない。
- ロジックを入れない。パース、絞り込み、失敗時の代替値は、テストが届く呼び出し側に書く。
- インスタンスメソッドを包むときは、第一引数でインスタンスを受け取る。

{{example LocalPackage/Sources/DataSource/Dependencies/DataClient.swift}}

### Entity {#entities}

Entity は普通の struct や enum です。必要に応じて `Sendable`、`Equatable`、`Codable` などに準拠させ、ビジネスロジックは書きません。

### Repository {#repositories}

Repository は Client を受け取り、型の付いたプロパティや関数を提供します。データの読み書きは必ず Repository を通します。

{{template LocalPackage/Sources/DataSource/Repositories/UserDefaultsRepository.swift}}

キーは `String` の拡張として 1 か所で定義します。

{{template LocalPackage/Sources/DataSource/Extensions/String+Extension.swift}}

:::details Repository が使うデバッグ用のスイッチ

生成されるスキームには環境変数が 2 つあり、どちらも初期状態ではオフです。`RESET_USER_DEFAULTS` は起動時に保存済みの値を消し、`SHOW_ALL_DATA` は保存済みの値を出力します。

{{template LocalPackage/Sources/DataSource/Extensions/ProcessInfo+Extension.swift}}

:::

### AppState {#app-state}

`AppState` には、アプリの起動中ずっと保持する状態だけを置きます。1 つの画面で完結する状態は Store に持たせます。

{{template LocalPackage/Sources/DataSource/Entities/AppState.swift}}

`AppStateClient` は、この状態をロックで保護します。`withLock` に渡した処理は全体がロックの中で実行されるので、読み出しから書き戻しまでが atomic になります。

{{template LocalPackage/Sources/DataSource/Dependencies/AppStateClient.swift}}

**ルール**

- `withLock` の中で `withLock` や `send` を呼ばない。このロックは再帰できない。
- アプリのコードから Stream に値を流すときは `appStateClient.send` を使い、bundle の `send` を直接呼ばない。

### 共有状態の購読 {#observing-state}

複数の Store が同じ値の変化に反応する場合は、その値を `AsyncStreamBundle` として `AppState` に定義します。複数の相手から購読でき、最新の値も覚えています。

{{template LocalPackage/Sources/DataSource/Entities/AsyncStreamBundle.swift}}

購読を始める前の値は届きません。後述の [ContentStore](#stores) のように、先に `latestValue` を読んでから購読を始めます。

## Model {#model}

アプリが何をするかを決めるレイヤーです。テストの対象もここです。

### AppDependencies {#app-dependencies}

`AppDependencies` はすべての Client をまとめたもので、Scene からは SwiftUI の Environment で取得できます。テストでは `testDependencies` を使い、必要な Client だけを差し替えます。

{{template LocalPackage/Sources/Model/AppDependencies.swift}}

### Service {#services}

Service には、複数の Store で使う可能性のあるロジックを置きます。Service 自体は状態を持ちません。必要な値は引数で受け取るか、`AppStateClient` を通して扱います。

{{template LocalPackage/Sources/Model/Services/CounterService.swift}}

**ルール**

- `init` で `AppDependencies` を受け取り、必要な Client や Repository をそこから作る。
- 基本は `struct` で定義し、必要な場合だけ `actor` にする。
- `LogService` も含め、ほかの Service に依存しない。共通の変換は Entity に、共通のデータの読み書きは Repository に移し、複数の Service を順に呼ぶ処理は Store か `AppDelegate` に置く。
- 失敗は `throws` で呼び出し元に伝え、呼び出し元でログに出す。ポーリングのように結果を待つ相手がいない処理では、エラーを `AppState` のストリームに流し、`AppDelegate` が購読して `LogService` に渡す。

:::details LogService: swift-log を使ったログ出力

{{template LocalPackage/Sources/Model/Services/LogService.swift}}

ログの内容は `DataSource` の enum で定義するので、イベントを 1 か所で一覧できます。

{{template LocalPackage/Sources/DataSource/Entities/Events/NoticeEvent.swift}}

:::

### Composable {#composable}

すべての Store は `Composable` に準拠します。`send` は、まず自分の `reduce` を実行し、次に同じ Action を親へ渡します。

{{template LocalPackage/Sources/Model/Composable.swift}}

### Store {#stores}

Store は 1 つの画面の状態を持ち、そのイベントを処理します。次の例では、値の読み込み、共有カウンターの購読、設定の保存を行います。

{{template LocalPackage/Sources/Model/Stores/ContentStore.swift}}

**ルール**

- 状態はすべて `init` の引数で渡せるようにする。テストやプレビューを好きな状態から始められる。
- デフォルト値はプロパティではなく `init` の引数に書く。
- 購読は `viewAppeared` で始め、`viewDisappeared` でキャンセルする。

### Action の命名 {#naming-actions}

Action には「何が起きたか」を、主語が先の過去形で名付けます。送信元の SwiftUI モディファイアの名前は使いません。

| イベント | パターン | 例 |
| :--- | :--- | :--- |
| View のライフサイクル | `viewAppeared`, `viewDisappeared` | `viewAppeared(String)` |
| Button | `…ButtonTapped` | `saveButtonTapped` |
| Toggle | `…ToggleSwitched` | `isEnabledToggleSwitched(Bool)` |
| Picker | `…PickerSelected` | `themePickerSelected(Theme)` |
| 値の変化 | `…Changed` | `sortOrderChanged(SortOrder)` |
| ジェスチャーやドロップ | `…Tapped`, `…Moved`, `…Dropped` | `filesDropped([URL])` |
| 非同期処理の結果 | `…Response` | `fetchImageResponse(Result<Data, any Error>)` |

### AppDelegate {#app-delegate}

アプリの起動時の処理は `Model` に置きます。これにより `UserInterface` を宣言的なコードだけに保てます。

{{template LocalPackage/Sources/Model/AppDelegate.swift iOS}}

:::details macOS 版

{{template LocalPackage/Sources/Model/AppDelegate.swift macOS}}

:::

## UserInterface {#user-interface}

Store の持つ状態を表示し、ユーザーの操作を Store に伝えるレイヤーです。画像やローカライズした文言はここにだけ置きます。

### View {#views}

View は Store を 1 つ持ち、名前は必ず `store` にします。`send` は非同期なので、Button からは `Task` の中で Action を送ります。

{{template LocalPackage/Sources/UserInterface/Views/ContentView.swift}}

`@StateObject` を使うと、Scene が再評価されても Store は一度しか作られません。そのために空の `ObservableObject` 準拠を付けていますが、画面の更新には Observation が使われます。

### Action を送る Binding {#bindings}

`Toggle` などの値が変わったときに Action を送るには、次の `Binding` のイニシャライザを使います。`onChange` と違い、Store 自身が値を更新したときには反応しません。

{{template LocalPackage/Sources/UserInterface/Extensions/Binding+Extension.swift}}

### Scene {#scenes}

Scene は Environment から `AppDependencies` を受け取り、最上位の Store に渡します。

{{template LocalPackage/Sources/UserInterface/Scenes/ContentScene.swift}}

### App のエントリーポイント {#entry-point}

App ターゲットにはエントリーポイントだけを置きます。それ以外はすべてローカルパッケージに入れます。

{{template ProjectName/ProjectNameApp.swift}}

## テスト {#testing}

アプリの振る舞いは Service と Store に集まっているので、この 2 つの Unit Test で主要な機能の大半を確かめられます。テストには Swift Testing を使います。

### Service のテスト {#testing-services}

テスト側で用意したロックを AppState として渡し、Service を呼んだあとに状態を確認します。

{{template LocalPackage/Tests/ModelTests/ServiceTests/CounterServiceTests.swift}}

### Store のテスト {#testing-stores}

必要な Client を差し替え、Action を送り、結果を確認します。Stream の値は少し遅れて届くので、`waitUntil` で待ちます。

{{template LocalPackage/Tests/ModelTests/StoreTests/ContentStoreTests.swift}}

:::details WaitUntil.swift

{{template LocalPackage/Tests/ModelTests/WaitUntil.swift}}

:::

### 親への通知のテスト {#testing-delegation}

`reduce` の中から別の Action を送る Store もあります。`TestStore` はその Action を記録し、`receive` で届いたことを確認できます。テスト対象の `EditorStore` は[次の章](#parent-child)で紹介します。

{{example LocalPackage/Tests/ModelTests/StoreTests/EditorStoreTests.swift}}

:::details TestStore.swift

{{template LocalPackage/Tests/ModelTests/TestStore.swift}}

:::

## 画面の組み合わせ {#composing}

ここで紹介する例は、生成されるプロジェクトには含まれません。そのままコピーして使えます。

### 親子の Store {#parent-child}

子の Store は、`action` クロージャを通してすべての Action を親に伝えます。次のエディターは保存するテキストを知らせるだけで、誰に使われるかは知りません。

{{example LocalPackage/Sources/Model/Stores/EditorStore.swift}}

親は子の Action を自分の case で包み、必要なものにだけ反応します。子を自分で作れるように、親が `AppDependencies` を保持します。`AppDependencies` を Action に載せて渡してはいけません。

{{example LocalPackage/Sources/Model/Stores/NoteStore.swift}}

View は、子の Store が存在する間だけ子の画面を表示します。

{{example LocalPackage/Sources/UserInterface/Views/NoteView.swift}}

### 画面遷移 {#navigation}

遷移先を `Path` という enum で定義し、各 case に Store を持たせます。遷移先ごとに case を 1 つ足せば、対応が必要な箇所をコンパイラーが教えてくれます。

{{example LocalPackage/Sources/DataSource/Entities/Note.swift}}

{{example LocalPackage/Sources/Model/Stores/HomeStore.swift}}

メモの一覧を持つのは `HomeStore` なので、`NoteStore` を経由して届く `textSaved` にも反応します。Action にメモの `id` を載せることで、どのメモを更新するかがわかります。

{{example LocalPackage/Sources/UserInterface/Views/HomeView.swift}}

テストでは、メモを開き、編集し、保存するというユーザーの操作をそのままたどれます。

{{example LocalPackage/Tests/ModelTests/StoreTests/HomeStoreTests.swift}}

## Claude Code スキル {#skills}

[LUCA-Skills](https://github.com/Kyome22/LUCA-Skills) を入れると、Claude Code が LUCA に沿って開発できるようになります。

| コマンド | 内容 |
| :--- | :--- |
| `/luca-setup` | `luca` で新しいプロジェクトを作る |
| `/luca-arch` | アーキテクチャについての質問に答える |
| `/luca-impl` | 3 つのレイヤーにまたがる機能を実装する |
| `/luca-test` | Service と Store の Unit Test を書く |

## LUCA で作られたアプリ {#apps}

- [RunCat Neo](https://github.com/runcat-dev/RunCatNeo): macOS のメニューバーで猫が走るアプリ
- [Telescopure](https://github.com/Kyome22/Telescopure): iOS 向けのミニマルなブラウザ
- [ShiftWindow](https://github.com/Kyome22/ShiftWindow): macOS 向けのウインドウ整列アプリ

:::footer

作者は [Kyome22](https://github.com/Kyome22) です。間違いを見つけたら [Issue](https://github.com/Kyome22/LUCA/issues) で教えてください。このページは [lobster.js](https://hacknock.github.io/lobsterjs/) で表示しています。

:::
