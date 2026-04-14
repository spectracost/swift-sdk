import Foundation

/// Background batching transport. Sends events to the ingestion endpoint
/// on a background task. Never blocks the caller.
final class Transport: @unchecked Sendable {
    private let endpoint: URL
    private let apiKey: String
    private let session: URLSession
    private let queue = DispatchQueue(label: "com.spectracost.transport", qos: .utility)
    private var buffer: [UsageEvent] = []
    private var flushTimer: DispatchSourceTimer?

    init(endpoint: String, apiKey: String, session: URLSession) {
        self.endpoint = URL(string: endpoint.trimmingCharacters(in: .init(charactersIn: "/")) + "/v1/events")
            ?? URL(string: "https://spectracost.com/ingest/v1/events")!
        self.apiKey = apiKey
        self.session = session
        scheduleFlush()
    }

    func enqueue(_ event: UsageEvent) {
        queue.async {
            self.buffer.append(event)
            if self.buffer.count >= 100 {
                self.flush()
            }
        }
    }

    private func scheduleFlush() {
        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now() + .seconds(1), repeating: .seconds(1))
        timer.setEventHandler { [weak self] in
            self?.flush()
        }
        timer.resume()
        flushTimer = timer
    }

    private func flush() {
        guard !buffer.isEmpty else { return }
        let batch = buffer
        buffer.removeAll(keepingCapacity: true)

        var request = URLRequest(url: endpoint)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("spectracost-sdk-swift/0.1.0", forHTTPHeaderField: "User-Agent")

        do {
            request.httpBody = try JSONEncoder().encode(batch)
        } catch {
            return
        }

        session.dataTask(with: request) { _, _, _ in
            // Fire-and-forget. A future enhancement can retry.
        }.resume()
    }
}
