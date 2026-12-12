import Testing

@testable import DataSource
@testable import Model

struct HomeStoreTests {
    @MainActor @Test
    func send_noteEditorTextSaved_onlyEditedNoteIsUpdated() async throws {
        let note = Note(id: 1, text: "Old")
        let sut = HomeStore(.testDependencies(), notes: [Note(id: 0, text: "Old"), note])
        await sut.send(.noteRowTapped(note))
        guard case let .note(noteStore) = try #require(sut.path.last) else { return }
        await noteStore.send(.editButtonTapped)
        let editor = try #require(noteStore.editor)
        editor.text = "New"
        await editor.send(.saveButtonTapped)
        #expect(sut.notes == [Note(id: 0, text: "Old"), Note(id: 1, text: "New")])
    }
}
