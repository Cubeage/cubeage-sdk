import Foundation

// MARK: - Network Errors

public enum NetworkError: Error, LocalizedError {
    case invalidURL
    case httpError(statusCode: Int, body: String)
    case decodingError(Error)
    case noData
    case requestFailed(Error)

    public var errorDescription: String? {
        switch self {
        case .invalidURL:
            return "Invalid URL"
        case .httpError(let code, let body):
            return "HTTP \(code): \(body)"
        case .decodingError(let err):
            return "Decoding error: \(err.localizedDescription)"
        case .noData:
            return "No data received"
        case .requestFailed(let err):
            return "Request failed: \(err.localizedDescription)"
        }
    }
}

// MARK: - NetworkClient

/// Thin URLSession wrapper with JSON encode/decode and exponential-backoff retry.
final class NetworkClient: Sendable {
    private let baseURL: String
    private let maxRetries: Int
    private let session: URLSession

    private static let encoder: JSONEncoder = {
        let e = JSONEncoder()
        e.keyEncodingStrategy = .useDefaultKeys
        return e
    }()

    private static let decoder: JSONDecoder = {
        let d = JSONDecoder()
        d.keyDecodingStrategy = .useDefaultKeys
        return d
    }()

    init(baseURL: String, maxRetries: Int = 3) {
        self.baseURL = baseURL.hasSuffix("/") ? String(baseURL.dropLast()) : baseURL
        self.maxRetries = maxRetries

        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 30
        config.timeoutIntervalForResource = 60
        self.session = URLSession(configuration: config)
    }

    // MARK: POST

    func post<T: Decodable>(_ path: String, body: some Encodable) async throws -> T {
        let url = try buildURL(path)
        let data = try Self.encoder.encode(body)

        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = data

        return try await performWithRetry(request: request)
    }

    // MARK: GET

    func get<T: Decodable>(_ path: String, params: [String: String] = [:]) async throws -> T {
        let url = try buildURL(path, queryItems: params.map { URLQueryItem(name: $0.key, value: $0.value) })

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        return try await performWithRetry(request: request)
    }

    // MARK: - Private helpers

    private func buildURL(_ path: String, queryItems: [URLQueryItem] = []) throws -> URL {
        let rawPath = path.hasPrefix("/") ? path : "/\(path)"
        guard var components = URLComponents(string: baseURL + rawPath) else {
            throw NetworkError.invalidURL
        }
        if !queryItems.isEmpty {
            components.queryItems = queryItems
        }
        guard let url = components.url else {
            throw NetworkError.invalidURL
        }
        return url
    }

    private func performWithRetry<T: Decodable>(request: URLRequest) async throws -> T {
        var lastError: Error = NetworkError.noData
        for attempt in 0..<max(1, maxRetries) {
            do {
                return try await perform(request: request)
            } catch {
                lastError = error
                // Don't retry on client errors (4xx)
                if case NetworkError.httpError(let code, _) = error, (400..<500).contains(code) {
                    throw error
                }
                if attempt < maxRetries - 1 {
                    let delay = UInt64(pow(2.0, Double(attempt))) * 1_000_000_000
                    try? await Task.sleep(nanoseconds: delay)
                }
            }
        }
        throw lastError
    }

    private func perform<T: Decodable>(request: URLRequest) async throws -> T {
        let (data, response): (Data, URLResponse)
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw NetworkError.requestFailed(error)
        }

        guard let http = response as? HTTPURLResponse else {
            throw NetworkError.noData
        }

        guard (200..<300).contains(http.statusCode) else {
            let body = String(data: data, encoding: .utf8) ?? ""
            throw NetworkError.httpError(statusCode: http.statusCode, body: body)
        }

        do {
            return try Self.decoder.decode(T.self, from: data)
        } catch {
            throw NetworkError.decodingError(error)
        }
    }
}
