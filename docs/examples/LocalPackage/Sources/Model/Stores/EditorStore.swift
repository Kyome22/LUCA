import Observation

@MainActor @Observable
public final class EditorStore: Composable, Identifiable {
    private let logService: LogService

    public var text: String
    public let action: (Action) async -> Void

    public init(
        _ appDependencies: AppDependencies,
        text: String = "",
        action: @escaping (Action) async -> Void = { _ in }
    ) {
        self.logService = .init(appDependencies)
        self.text = text
        self.action = action
    }

    public func reduce(_ action: Action) async {
        switch action {
        case let .viewAppeared(screenName):
            logService.notice(.screenView(name: screenName))

        case .saveButtonTapped:
            await send(.textSaved(text))

        case .cancelButtonTapped, .textSaved:
            break
        }
    }

    public enum Action: Sendable {
        case viewAppeared(String)
        case saveButtonTapped
        case cancelButtonTapped
        case textSaved(String)
    }
}
