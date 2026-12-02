import Testing
@testable import KeymoleCore

@Suite struct HandoffRequestTests {
    @Test func requiresConfirmationOnlyWhenUnprotected() {
        for guarded in [true, false] {
            let request = HandoffRequest(guarded: guarded, lifetime: 604800, now: 10)
            #expect(request.guarded == guarded)
            #expect(request.lifetime == 604800)
            #expect(request.canSave(confirmedUnprotected: false, now: 20) == guarded)
            #expect(request.canSave(confirmedUnprotected: true, now: 20))
        }
    }

    @Test func expiresAtDeadlineEvenAfterConfirmation() {
        let request = HandoffRequest(guarded: false, lifetime: 86400, now: 10)
        #expect(request.canSave(confirmedUnprotected: true, now: 309.99))
        #expect(request.isExpired(now: 310))
        #expect(!request.canSave(confirmedUnprotected: true, now: 310))
    }

    @Test func concurrentRequestsHaveSeparateIDsAndDeadlines() {
        let first = HandoffRequest(guarded: true, lifetime: 86400, now: 10)
        let second = HandoffRequest(guarded: false, lifetime: 604800, now: 20)
        #expect(first.id != second.id)
        #expect(first.isExpired(now: 310))
        #expect(!second.isExpired(now: 310))
    }
}
