import DataSource
import Observation

@MainActor @Observable
public final class HomeStore: Composable {
    private let appDependencies: AppDependencies

    public var path: [Path]
    public var notes: [Note]
    public let action: (Action) async -> Void

    public init(
        _ appDependencies: AppDependencies,
        path: [Path] = [],
        notes: [Note] = [],
        action: @escaping (Action) async -> Void = { _ in }
    ) {
        self.appDependencies = appDependencies
        self.path = path
        self.notes = notes
        self.action = action
    }

    public func reduce(_ action: Action) async {
        switch action {
        case let .noteRowTapped(note):
            path.append(.note(.init(appDependencies, note: note.text, action: { [weak self] in
                await self?.send(.note(note.id, $0))
            })))

        case let .note(id, .editor(.textSaved(text))):
            guard let index = notes.firstIndex(where: { $0.id == id }) else { return }
            notes[index].text = text

        case .note:
            break
        }
    }

    public enum Action: Sendable {
        case noteRowTapped(Note)
        case note(Note.ID, NoteStore.Action)
    }

    public enum Path: Hashable {
        case note(NoteStore)

        var id: Int {
            switch self {
            case let .note(store):
                Int(bitPattern: ObjectIdentifier(store))
            }
        }

        public func hash(into hasher: inout Hasher) {
            hasher.combine(id)
        }

        public static func ==(lhs: Path, rhs: Path) -> Bool {
            lhs.id == rhs.id
        }
    }
}
