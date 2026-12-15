import Testing
@testable import PlayerCore

struct EpisodeMarkersTests {
    @Test func cleansOrderDuplicatesAndBlankTitles() {
        let raw = [
            EpisodeMarker(title: "Two", start: 60),
            EpisodeMarker(title: " ", start: 0),
            EpisodeMarker(title: "Again", start: 60)
        ]
        #expect(EpisodeMarkers.cleaned(raw) == [
            EpisodeMarker(title: "Part 1", start: 0),
            EpisodeMarker(title: "Two", start: 60)
        ])
    }

    @Test func aSingleMarkerIsDropped() {
        #expect(EpisodeMarkers.cleaned([EpisodeMarker(title: "Whole", start: 0)]).isEmpty)
    }

    @Test func findsTheCurrentMarker() {
        let markers = [EpisodeMarker(title: "A", start: 10), EpisodeMarker(title: "B", start: 60)]
        #expect(EpisodeMarkers.current(in: markers, at: 5) == nil)
        #expect(EpisodeMarkers.current(in: markers, at: 10) == 0)
        #expect(EpisodeMarkers.current(in: markers, at: 59.5) == 0)  // current() allows 0.25 s for seek rounding
        #expect(EpisodeMarkers.current(in: markers, at: 60) == 1)
    }
}
