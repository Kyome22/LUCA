import Observation

@MainActor @Observable
public final class HomeStore: Composable {
    private let appDependencies: AppDependencies

    public var path: [Path]
    public var notes: [String]
    public let action: (Action) async -> Void

    public init(
        _ appDependencies: AppDependencies,
        path: [Path] = [],
        notes: [String] = [],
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
            path.append(.note(.init(appDependencies, note: note, action: { [weak self] in
                await self?.send(.note($0))
            })))

        case .note:
            break
        }
    }

    public enum Action: Sendable {
        case noteRowTapped(String)
        case note(NoteStore.Action)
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
