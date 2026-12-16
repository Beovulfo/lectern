import Testing
@testable import PlayerCore

@Suite("Adding several folders")
struct BatchAddTests {
    @Test func keepsNamesThatAreFree() {
        #expect(BatchAdd.uniqueNames(["Biology", "Physics"], existing: ["History"]) == ["Biology", "Physics"])
    }

    @Test func numbersNamesTakenInTheLibraryIgnoringCase() {
        #expect(BatchAdd.uniqueNames(["biology", "Physics"], existing: ["Biology", "Biology 2"])
            == ["biology 3", "Physics"])
    }

    @Test func numbersNamesRepeatedInThePick() {
        #expect(BatchAdd.uniqueNames(["Week 1", "Week 1", "Week 1"], existing: [])
            == ["Week 1", "Week 1 2", "Week 1 3"])
    }

    @Test func blankNamesBecomePlaylist() {
        #expect(BatchAdd.uniqueNames(["  ", ""], existing: ["Playlist"]) == ["Playlist 2", "Playlist 3"])
    }

    @Test func summarySaysWhatWillHappen() {
        #expect(BatchAdd.summary(adding: 0, merged: false) == "Nothing new to add")
        #expect(BatchAdd.summary(adding: 1, merged: true) == "1 playlist will be created")
        #expect(BatchAdd.summary(adding: 6, merged: false) == "6 playlists will be created")
        #expect(BatchAdd.summary(adding: 6, merged: true) == "1 playlist with 6 sections will be created")
    }

    @Test func actionTitleCountsPlaylists() {
        #expect(BatchAdd.actionTitle(adding: 6, merged: false) == "Add 6 Playlists")
        #expect(BatchAdd.actionTitle(adding: 6, merged: true) == "Add Playlist")
        #expect(BatchAdd.actionTitle(adding: 1, merged: false) == "Add Playlist")
    }

    @Test func mergeNameIsTheSharedParent() {
        #expect(BatchAdd.suggestedMergeName(parents: ["Year 2", "Year 2"], names: ["Biology", "Physics"]) == "Year 2")
    }

    @Test func mergeNameFallsBackToTheFirstPick() {
        #expect(BatchAdd.suggestedMergeName(parents: ["Year 1", "Year 2"], names: ["Biology", "Physics"]) == "Biology")
        #expect(BatchAdd.suggestedMergeName(parents: ["Documents", "Documents"], names: ["Biology", "Physics"])
            == "Biology")
    }
}
