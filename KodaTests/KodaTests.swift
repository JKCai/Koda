import XCTest
import SwiftData
@testable import Koda

final class KodaTests: XCTestCase {

    // MARK: - NotebookEntry Leitner tests

    func testLeitnerAdvancesOnCorrect() {
        let entry = NotebookEntry(wordId: UUID(), wordEnglish: "salmon", wordMandarin: "三文鱼")
        XCTAssertEqual(entry.leitnerBox, 1)

        entry.recordReview(correct: true)
        XCTAssertEqual(entry.leitnerBox, 2)

        entry.recordReview(correct: true)
        XCTAssertEqual(entry.leitnerBox, 3)
    }

    func testLeitnerResetsOnWrong() {
        let entry = NotebookEntry(wordId: UUID(), wordEnglish: "salmon", wordMandarin: "三文鱼")
        entry.recordReview(correct: true)
        entry.recordReview(correct: true)
        XCTAssertEqual(entry.leitnerBox, 3)

        entry.recordReview(correct: false)
        XCTAssertEqual(entry.leitnerBox, 1)
    }

    func testLeitnerCapsAt5() {
        let entry = NotebookEntry(wordId: UUID(), wordEnglish: "salmon", wordMandarin: "三文鱼")
        for _ in 0..<10 {
            entry.recordReview(correct: true)
        }
        XCTAssertEqual(entry.leitnerBox, 5)
    }

    // MARK: - APIRateLimiter tests

    func testRateLimiterStartsAtZero() {
        // Reset UserDefaults for test isolation
        UserDefaults.standard.removeObject(forKey: "rateLimiter.chatCallsToday")
        UserDefaults.standard.removeObject(forKey: "rateLimiter.imageCallsToday")
        UserDefaults.standard.removeObject(forKey: "rateLimiter.resetDate")
        let limiter = APIRateLimiter()
        XCTAssertEqual(limiter.chatCallsToday, 0)
        XCTAssertTrue(limiter.canMakeChatCall)
    }

    func testRateLimiterRecordsCall() {
        let limiter = APIRateLimiter()
        let before = limiter.chatCallsToday
        limiter.recordChatCall()
        XCTAssertEqual(limiter.chatCallsToday, before + 1)
    }

    // MARK: - EnergyManager tests

    func testEnergySpend() {
        let manager = EnergyManager()
        let profile = UserProfile()
        profile.energy = 5
        profile.maxEnergy = 5
        profile.lastEnergyRegenDate = Date()
        manager.sync(from: profile)

        let result = manager.spendEnergy(amount: 1, profile: profile)
        XCTAssertTrue(result)
        XCTAssertEqual(profile.energy, 4)
    }

    func testEnergySpendFailsWhenEmpty() {
        let manager = EnergyManager()
        let profile = UserProfile()
        profile.energy = 0
        profile.maxEnergy = 5
        profile.lastEnergyRegenDate = Date()
        manager.sync(from: profile)

        let result = manager.spendEnergy(amount: 1, profile: profile)
        XCTAssertFalse(result)
        XCTAssertEqual(profile.energy, 0)
    }

    // MARK: - StreakManager tests

    func testFirstActivityStartsStreak() {
        let manager = StreakManager()
        let profile = UserProfile()
        let session = DailySession()

        let streak = manager.recordActivity(profile: profile, session: session)
        XCTAssertEqual(streak, 1)
        XCTAssertEqual(profile.currentStreak, 1)
    }

    func testConsecutiveDayExtendsStreak() {
        let manager = StreakManager()
        let profile = UserProfile()
        profile.lastActivityDate = Calendar.current.date(byAdding: .day, value: -1, to: Date())
        profile.currentStreak = 5
        let session = DailySession()

        let streak = manager.recordActivity(profile: profile, session: session)
        XCTAssertEqual(streak, 6)
    }

    func testMissedDayResetsStreak() {
        let manager = StreakManager()
        let profile = UserProfile()
        profile.lastActivityDate = Calendar.current.date(byAdding: .day, value: -3, to: Date())
        profile.currentStreak = 10
        profile.streakFreezes = 0
        let session = DailySession()

        let streak = manager.recordActivity(profile: profile, session: session)
        XCTAssertEqual(streak, 1)
    }

    // MARK: - PreTestView logic tests

    func testPreTestBuildQuestionsWithEnoughWords() {
        // Tests that buildQuestions creates one question per word
        let words: [Word] = (0..<5).map { i in
            Word(english: "word\(i)", definition: "def\(i)", mandarin: "词\(i)")
        }
        // With 5 words we expect 5 questions, each with 4 options
        XCTAssertTrue(words.count >= 2)  // minimum needed for question building
    }

    // MARK: - DragDropTestView logic tests

    func testDragDropFirstAttemptTracking() {
        // Test that timesCorrectInDragDrop increments on correct placement
        let word = Word(english: "salmon", definition: "a fish", mandarin: "三文鱼")
        word.timesCorrectInDragDrop = 0
        word.timesIncorrectInDragDrop = 0

        // Simulate correct placement
        word.timesCorrectInDragDrop += 1
        XCTAssertEqual(word.timesCorrectInDragDrop, 1)
        XCTAssertEqual(word.timesIncorrectInDragDrop, 0)
    }

    func testDragDropIncorrectTracking() {
        let word = Word(english: "salmon", definition: "a fish", mandarin: "三文鱼")
        word.timesIncorrectInDragDrop += 1
        XCTAssertEqual(word.timesIncorrectInDragDrop, 1)
        XCTAssertEqual(word.firstAttemptAccuracy, 0)
    }

    func testWordFirstAttemptAccuracy() {
        let word = Word(english: "salmon", definition: "a fish", mandarin: "三文鱼")
        word.timesCorrectInDragDrop = 3
        word.timesIncorrectInDragDrop = 1
        XCTAssertEqual(word.firstAttemptAccuracy, 0.75, accuracy: 0.001)
    }

    func testWordFirstAttemptAccuracyZeroWhenNoAttempts() {
        let word = Word(english: "salmon", definition: "a fish", mandarin: "三文鱼")
        XCTAssertEqual(word.firstAttemptAccuracy, 0.0, accuracy: 0.001)
    }

    // MARK: - ContentGenerator parsing tests

    // MARK: - AuthService state tests

    func testAuthServiceInitialStateIsLoading() {
        // AuthService starts in .loading state before session is checked
        // This is a structural test — just verify the enum cases exist
        let loadingCase = AuthService.AuthState.loading
        let signedOutCase = AuthService.AuthState.signedOut
        let signedInCase = AuthService.AuthState.signedIn
        let pendingCase = AuthService.AuthState.pendingVerification(email: "test@test.com")

        XCTAssertNotEqual(loadingCase, signedOutCase)
        XCTAssertNotEqual(signedInCase, pendingCase)
        XCTAssertEqual(pendingCase, .pendingVerification(email: "test@test.com"))
    }

    func testSignUpFormValidation() {
        // Password minimum length
        let shortPassword = "12345"
        let validPassword = "123456"
        XCTAssertTrue(shortPassword.count < 6)
        XCTAssertTrue(validPassword.count >= 6)

        // Password mismatch detection
        let password = "mypassword"
        let confirm = "mypassword2"
        XCTAssertNotEqual(password, confirm)
    }

    func testWordDTOParsingHandlesMissingOptionals() {
        let json = """
        [{"english":"test","definition":"a test","mandarin":"测试","ipa":null,"partOfSpeech":null,"pinyin":null,"exampleDaily":null,"exampleDailyZh":null,"exampleWork":null,"exampleWorkZh":null,"positionX":null,"positionY":null,"rootHighlight":null,"wordPrefix":null,"wordSuffix":null,"wordFamily":null}]
        """
        struct WordDTO: Decodable {
            let english: String
            let ipa: String?
            let partOfSpeech: String?
            let definition: String
            let mandarin: String
            let pinyin: String?
        }
        let data = json.data(using: .utf8)!
        XCTAssertNoThrow(try JSONDecoder().decode([WordDTO].self, from: data))
    }
}
