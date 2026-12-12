import Testing

@testable import DataSource
@testable import Model

struct NoteStoreTests {
    @MainActor @Test
    func send_editorSaveButtonTapped_noteIsUpdated() async {
        let sut = NoteStore(.testDependencies(), note: "Old")
        await sut.send(.editButtonTapped)
        sut.editor?.text = "New"
        await sut.editor?.send(.saveButtonTapped)
        #expect(sut.note == "New")
        #expect(sut.editor == nil)
    }
}
