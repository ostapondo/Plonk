import Foundation

struct E2EFailure: Error, CustomStringConvertible {
    let description: String

    init(_ description: String) { self.description = description }
}

func require(_ condition: Bool, _ message: String) throws {
    if !condition { throw E2EFailure(message) }
}

struct API {
    static let port = 53917
    let tokenFile: URL

    func request(_ path: String, sending body: [String: Any]? = nil, authenticated: Bool = true,
                 timeout: TimeInterval = 10) throws -> [String: Any] {
        var request = URLRequest(url: URL(string: "http://127.0.0.1:\(Self.port)\(path)")!,
                                 timeoutInterval: timeout)
        if authenticated {
            let token = try String(contentsOf: tokenFile, encoding: .utf8)
            request.setValue(token.trimmingCharacters(in: .whitespacesAndNewlines), forHTTPHeaderField: "X-Plonk-Token")
        }
        if let body {
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }

        let configuration = URLSessionConfiguration.ephemeral
        configuration.connectionProxyDictionary = [:]
        let session = URLSession(configuration: configuration)
        defer { session.invalidateAndCancel() }
        let response = Response()
        session.dataTask(with: request) { data, urlResponse, error in
            response.result = (data, urlResponse, error)
            response.ready.signal()
        }.resume()
        guard response.ready.wait(timeout: .now() + timeout + 1) == .success,
              let (data, urlResponse, error) = response.result else {
            throw E2EFailure("\(path): request timed out")
        }
        if let error { throw error }
        guard let status = (urlResponse as? HTTPURLResponse)?.statusCode else {
            throw E2EFailure("\(path): missing HTTP response")
        }
        guard status == 200 else {
            let message = data.flatMap { try? JSONSerialization.jsonObject(with: $0) as? [String: Any] }?["error"]
            throw E2EFailure("\(path): HTTP \(status)" + (message.map { " — \($0)" } ?? ""))
        }
        guard let data, let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            throw E2EFailure("\(path): expected a JSON object")
        }
        return json
    }

    private final class Response: @unchecked Sendable {
        // The callback publishes its result before signalling the waiting caller.
        let ready = DispatchSemaphore(value: 0)
        var result: (Data?, URLResponse?, Error?)?
    }
}
