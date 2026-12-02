import FichaCore
import Foundation
import Testing

struct CardStandingTests {
    @Test("a card neither flagged, buried nor set aside is in Lucas's reviews")
    func neitherFlaggedBuriedNorSetAsideIsInReviews() {
        #expect(CardStanding(flag: nil, buriedAt: nil, setAsideBy: []) == .inReviews)
    }

    @Test("a flagged card is flagged, with its flag", .bug(id: 540))
    func flaggedIsFlagged() {
        #expect(CardStanding(flag: flag, buriedAt: nil, setAsideBy: []) == .flagged(flag))
    }

    @Test("a buried card is buried, and a flagged buried card is buried and keeps its flag")
    func buriedIsBuried() {
        #expect(CardStanding(flag: nil, buriedAt: buriedAt, setAsideBy: []) == .buried(at: buriedAt, flag: nil))
        #expect(CardStanding(flag: flag, buriedAt: buriedAt, setAsideBy: []) == .buried(at: buriedAt, flag: flag))
    }

    @Test("a card in a set-aside deck is set aside rather than in Lucas's reviews")
    func setAsideWinsOverReviews() {
        #expect(CardStanding(flag: nil, buriedAt: nil, setAsideBy: ["filosofía"]) == .setAside(by: ["filosofía"]))
    }

    @Test("a flagged card in a set-aside deck is flagged", .bug(id: 540))
    func aFlagWinsOverSetAside() {
        #expect(CardStanding(flag: flag, buriedAt: nil, setAsideBy: ["filosofía"]) == .flagged(flag))
    }

    @Test("a buried card in a set-aside deck is buried, and keeps its flag")
    func buriedWinsOverSetAside() {
        #expect(
            CardStanding(flag: nil, buriedAt: buriedAt, setAsideBy: ["filosofía"]) == .buried(at: buriedAt, flag: nil))
        #expect(
            CardStanding(flag: flag, buriedAt: buriedAt, setAsideBy: ["filosofía"]) == .buried(at: buriedAt, flag: flag)
        )
    }

    @Test(
        "a card's set-aside decks are its deck alone when it's set aside, never a deck whose name is its folder's",
        .bug(id: 620))
    func setAsideDecksAreTheCardsDeckAlone() {
        let setAsideDecks: Set = ["Idiomas", "Idiomas::Inglés::Verbos", "Historia", "Idiomas::Francés"]

        #expect(
            CardStanding.setAsideDecks(of: ["Idiomas::Inglés::Verbos"], among: setAsideDecks)
                == ["Idiomas::Inglés::Verbos"])
        #expect(CardStanding.setAsideDecks(of: ["Idiomas::Inglés"], among: setAsideDecks).isEmpty)
        #expect(CardStanding.setAsideDecks(of: ["Historia Argentina"], among: setAsideDecks).isEmpty)
        #expect(CardStanding.setAsideDecks(of: [""], among: setAsideDecks).isEmpty)
        #expect(CardStanding.setAsideDecks(of: [""], among: [""]) == [""])
    }

    @Test(
        "a card in several decks is set aside by all of them when every one is set aside, and by none while any isn't",
        .bug(id: 622))
    func aCardInSeveralDecksIsSetAsideByAllOrNone() {
        let setAsideDecks: Set = ["Filosofía", "Lenguaje", "Idiomas"]

        #expect(
            CardStanding.setAsideDecks(of: ["Filosofía", "Lenguaje"], among: setAsideDecks)
                == ["Filosofía", "Lenguaje"])
        #expect(CardStanding.setAsideDecks(of: ["Filosofía", "Historia"], among: setAsideDecks).isEmpty)
        #expect(CardStanding.setAsideDecks(of: ["Idiomas::Inglés", "Lenguaje"], among: setAsideDecks).isEmpty)
        #expect(CardStanding.setAsideDecks(of: ["Lenguaje"], among: setAsideDecks) == ["Lenguaje"])
    }

    @Test(
        "a card is due only in Lucas's reviews: flagged, buried or set aside, it has no due time even once its wait is over"
    )
    func dueOnlyInReviews() {
        let started = WayStanding.started(.graduated, interval: .days(5), due: start, memory: nil)
        let later = start.addingTimeInterval(60)

        #expect(CardStanding.inReviews.due(given: started) == start)
        #expect(CardStanding.inReviews.isDue(at: later, given: started))
        for outOfReviews in [CardStanding.flagged(flag), .buried(at: buriedAt, flag: nil), .setAside(by: ["historia"])]
        {
            #expect(outOfReviews.due(given: started) == nil)
            #expect(!outOfReviews.isDue(at: later, given: started))
        }
    }

    @Test("a card is new only in Lucas's reviews: not while it's flagged, buried or set aside", .bug(id: 541))
    func newOnlyInReviews() {
        #expect(CardStanding.inReviews.isNew(given: .new))
        for outOfReviews in [
            CardStanding.flagged(flag), .buried(at: buriedAt, flag: flag), .setAside(by: ["historia"]),
        ] {
            #expect(!outOfReviews.isNew(given: .new))
        }
    }
}

// The hour, the day and the start these tests count from are the scheduler's
// tests', in SchedulerFixtures.swift.
private let flag = Flag(note: "Falta un ejemplo", flaggedAt: start.addingTimeInterval(-3_600))
private let buriedAt = start.addingTimeInterval(-60)
