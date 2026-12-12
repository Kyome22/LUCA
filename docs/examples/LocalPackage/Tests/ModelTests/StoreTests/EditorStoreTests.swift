import Testing

@testable import DataSource
@testable import Model

struct EditorStoreTests {
    @MainActor @Test
    func send_saveButtonTapped_textSavedIsDelegated() async {
        let sut = TestStore { action in
            EditorStore(.testDependencies(), text: "Hello", action: action)
        }
        await sut.send(.saveButtonTapped)
        sut.receive {
            if case .textSaved("Hello") = $0 { true } else { false }
        }
    }
}
