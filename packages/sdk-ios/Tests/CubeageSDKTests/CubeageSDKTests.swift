import XCTest
@testable import CubeageSDK

final class CubeageSDKTests: XCTestCase {

    // MARK: - AnyCodable round-trip

    func testAnyCodableString() throws {
        let original = AnyCodable("hello")
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(AnyCodable.self, from: data)
        XCTAssertEqual(decoded.value as? String, "hello")
    }

    func testAnyCodableInt() throws {
        let original = AnyCodable(42)
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(AnyCodable.self, from: data)
        XCTAssertEqual(decoded.value as? Int, 42)
    }

    func testAnyCodableDouble() throws {
        let original = AnyCodable(3.14)
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(AnyCodable.self, from: data)
        XCTAssertEqual(decoded.value as? Double, 3.14)
    }

    func testAnyCodableBool() throws {
        let original = AnyCodable(true)
        let data = try JSONEncoder().encode(original)
        let decoded = try JSONDecoder().decode(AnyCodable.self, from: data)
        XCTAssertEqual(decoded.value as? Bool, true)
    }

    // MARK: - QueuedEvent

    func testQueuedEventEncoding() throws {
        let event = QueuedEvent(name: "test_event", properties: ["score": 100])
        let data = try JSONEncoder().encode(event)
        let decoded = try JSONDecoder().decode(QueuedEvent.self, from: data)
        XCTAssertEqual(decoded.name, "test_event")
        XCTAssertEqual(decoded.properties?["score"]?.value as? Int, 100)
    }

    // MARK: - EventQueue (UserDefaults)

    func testEventQueuePersistence() {
        let defaults = UserDefaults(suiteName: "test_cubeage_\(UUID().uuidString)")!
        let queue = EventQueue(defaults: defaults)

        queue.append(QueuedEvent(name: "event1"))
        queue.append(QueuedEvent(name: "event2"))

        let loaded = queue.load()
        XCTAssertEqual(loaded.count, 2)
        XCTAssertEqual(loaded[0].name, "event1")
        XCTAssertEqual(loaded[1].name, "event2")
    }

    func testEventQueueDrain() {
        let defaults = UserDefaults(suiteName: "test_cubeage_\(UUID().uuidString)")!
        let queue = EventQueue(defaults: defaults)

        queue.append(QueuedEvent(name: "e1"))
        queue.append(QueuedEvent(name: "e2"))

        let drained = queue.drainAll()
        XCTAssertEqual(drained.count, 2)
        XCTAssertEqual(queue.load().count, 0)
    }

    func testEventQueuePrepend() {
        let defaults = UserDefaults(suiteName: "test_cubeage_\(UUID().uuidString)")!
        let queue = EventQueue(defaults: defaults)

        queue.append(QueuedEvent(name: "existing"))
        queue.prependAll([QueuedEvent(name: "prepended")])

        let loaded = queue.load()
        XCTAssertEqual(loaded[0].name, "prepended")
        XCTAssertEqual(loaded[1].name, "existing")
    }

    // MARK: - CubeageConfig defaults

    func testConfigDefaults() {
        let config = CubeageConfig(gameId: 999)
        XCTAssertEqual(config.backendUrl, "https://cubeage.com")
        XCTAssertEqual(config.platform, "ios")
        XCTAssertEqual(config.maxQueueSize, 20)
        XCTAssertEqual(config.flushIntervalSeconds, 5)
        XCTAssertEqual(config.maxRetries, 3)
        XCTAssertEqual(config.configCacheTTL, 300)
    }
}
