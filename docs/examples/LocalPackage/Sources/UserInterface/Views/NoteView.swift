import Model
import SwiftUI

struct NoteView: View {
    @Bindable var store: NoteStore

    var body: some View {
        Text(store.note)
            .toolbar {
                Button("Edit") {
                    Task { await store.send(.editButtonTapped) }
                }
            }
            .sheet(item: $store.editor) { store in
                EditorView(store: store)
            }
    }
}

struct EditorView: View {
    @Bindable var store: EditorStore

    var body: some View {
        NavigationStack {
            TextEditor(text: $store.text)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button("Cancel") {
                            Task { await store.send(.cancelButtonTapped) }
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button("Save") {
                            Task { await store.send(.saveButtonTapped) }
                        }
                    }
                }
        }
        .task {
            await store.send(.viewAppeared(String(describing: Self.self)))
        }
    }
}
