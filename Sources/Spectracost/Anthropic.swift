import Foundation

extension Spectracost {
    public struct AnthropicMessage: Sendable {
        public var role: String
        public var content: String

        public init(role: String, content: String) {
            self.role = role
            self.content = content
        }
    }

    public struct MessagesRequest: Sendable {
        public var model: String
        public var maxTokens: UInt32
        public var messages: [AnthropicMessage]

        public init(model: String, maxTokens: UInt32, messages: [AnthropicMessage]) {
            self.model = model
            self.maxTokens = maxTokens
            self.messages = messages
        }
    }

    public struct MessagesResponse: Sendable {
        public var id: String?
        public var model: String?
        public var contentBlocks: [ContentBlock]
        public var usage: AnthropicUsage?

        public var firstText: String? {
            contentBlocks.first(where: { $0.type == "text" })?.text
        }
    }

    public struct ContentBlock: Sendable {
        public var type: String
        public var text: String?
    }

    public struct AnthropicUsage: Sendable {
        public var inputTokens: UInt32
        public var outputTokens: UInt32
        public var cacheReadInputTokens: UInt32
    }

    /// Send a messages request to Anthropic and emit a telemetry event.
    public func anthropicMessages(
        _ request: MessagesRequest,
        attribution: Attribution? = nil
    ) async throws -> MessagesResponse {
        guard let apiKey = options.anthropicAPIKey else {
            throw Error.missingCredential("anthropicAPIKey")
        }
        let baseURL = options.anthropicBaseURL ?? "https://api.anthropic.com"
        let url = URL(string: baseURL.trimmingCharacters(in: .init(charactersIn: "/")) + "/v1/messages")!

        let body: [String: Any] = [
            "model": request.model,
            "max_tokens": request.maxTokens,
            "messages": request.messages.map { ["role": $0.role, "content": $0.content] },
        ]
        let payload = try JSONSerialization.data(withJSONObject: body)

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue(apiKey, forHTTPHeaderField: "x-api-key")
        req.setValue("2023-06-01", forHTTPHeaderField: "anthropic-version")
        req.httpBody = payload

        let start = Date()
        let (data, response) = try await urlSession.data(for: req)
        let latencyMs = UInt32(Date().timeIntervalSince(start) * 1000)
        let provider = ProviderDetection.resolve(baseURL: options.anthropicBaseURL, classHint: "anthropic")

        guard let http = response as? HTTPURLResponse else {
            throw Error.invalidResponse
        }
        if http.statusCode >= 300 {
            emit(buildEvent(
                provider: provider,
                model: request.model,
                endpoint: "messages",
                inputTokens: 0, outputTokens: 0, cachedTokens: 0,
                latencyMs: latencyMs, status: "error",
                attribution: attribution
            ))
            throw Error.providerError(
                status: http.statusCode,
                body: String(data: data, encoding: .utf8) ?? ""
            )
        }

        let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] ?? [:]
        let contentBlocks = (json["content"] as? [[String: Any]] ?? []).map { raw in
            ContentBlock(
                type: (raw["type"] as? String) ?? "",
                text: raw["text"] as? String
            )
        }
        let usage = (json["usage"] as? [String: Any]).map { raw in
            AnthropicUsage(
                inputTokens: UInt32((raw["input_tokens"] as? Int) ?? 0),
                outputTokens: UInt32((raw["output_tokens"] as? Int) ?? 0),
                cacheReadInputTokens: UInt32((raw["cache_read_input_tokens"] as? Int) ?? 0)
            )
        }

        emit(buildEvent(
            provider: provider,
            model: request.model,
            endpoint: "messages",
            inputTokens: usage?.inputTokens ?? 0,
            outputTokens: usage?.outputTokens ?? 0,
            cachedTokens: usage?.cacheReadInputTokens ?? 0,
            latencyMs: latencyMs,
            status: "success",
            attribution: attribution
        ))

        return MessagesResponse(
            id: json["id"] as? String,
            model: json["model"] as? String,
            contentBlocks: contentBlocks,
            usage: usage
        )
    }
}
