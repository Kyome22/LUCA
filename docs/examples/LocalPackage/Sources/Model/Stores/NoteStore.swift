import Observation

@MainActor @Observable
public final class NoteStore: Composable {
    private let appDependencies: AppDependencies

    public var note: String
    public var editor: EditorStore?
    public let action: (Action) async -> Void

    public init(
        _ appDependencies: AppDependencies,
        note: String = "",
        editor: EditorStore? = nil,
        action: @escaping (Action) async -> Void = { _ in }
    ) {
        self.appDependencies = appDependencies
        self.note = note
        self.editor = editor
        self.action = action
    }

    public func reduce(_ action: Action) async {
        switch action {
        case .editButtonTapped:
            editor = .init(appDependencies, text: note, action: { [weak self] in
                await self?.send(.editor($0))
            })

        case let .editor(.textSaved(text)):
            note = text
            editor = nil

        case .editor(.cancelButtonTapped):
            editor = nil

        case .editor:
            break
        }
    }

    public enum Action: Sendable {
        case editButtonTapped
        case editor(EditorStore.Action)
    }
}
