import Model
import SwiftUI

struct HomeView: View {
    @StateObject var store: HomeStore

    var body: some View {
        NavigationStack(path: $store.path) {
            List(store.notes, id: \.self) { note in
                Button(note) {
                    Task { await store.send(.noteRowTapped(note)) }
                }
            }
            .navigationDestination(for: HomeStore.Path.self) { path in
                switch path {
                case let .note(store):
                    NoteView(store: store)
                }
            }
        }
    }
}

extension HomeStore: ObservableObject {}
