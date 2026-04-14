import Foundation

extension Spectracost {
    public struct ChatMessage: Codable, Sendable {
        public var role: String
        public var content: String

        public init(role: String, content: String) {
            self.role = role
            self.content = content
        }
    }

    public struct ChatRequest: Sendable {
        public var model: String
        public var messages: [ChatMessage]
        public var maxTokens: UInt32?

        public init(model: String, messages: [ChatMessage], maxTokens: UInt32? = nil) {
            self.model = model
            self.messages = messages
            self.maxTokens = maxTokens
        }
    }

    public struct ChatResponse: Sendable {
        public var id: String?
        public var model: String?
        public var choices: [ChatChoice]
        public var usage: ChatUsage?

        public var firstMessage: String? {
            choices.first?.message.content
        }
    }

    public struct ChatChoice: Sendable {
        public var message: ChatMessage
        public var finishReason: String?
    }

    public struct ChatUsage: Sendable {
        public var promptTokens: UInt32
        public var completionTokens: UInt32
        public var totalTokens: UInt32
    }

    /// Send a chat completion through Spectracost and emit a telemetry event.
    public func openAIChat(
        _ request: ChatRequest,
        attribution: Attribution? = nil
    ) async throws -> ChatResponse {
        guard let apiKey = options.openAIAPIKey else {
            throw Error.missingCredential("openAIAPIKey")
        }
        let baseURL = options.openAIBaseURL ?? "https://api.openai.com"
        let url = URL(string: baseURL.trimmingCharacters(in: .init(charactersIn: "/")) + "/v1/chat/completions")!

        var body: [String: Any] = [
            "model": request.model,
            "messages": request.messages.map { ["role": $0.role, "content": $0.content] },
        ]
        if let max = request.maxTokens { body["max_tokens"] = max }
        let payload = try JSONSerialization.data(withJSONObject: body)

        var req = URLRequest(url: url)
        req.httpMethod = "POST"
        req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        req.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        req.httpBody = payload

        let start = Date()
        let (data, response) = try await urlSession.data(for: req)
        let latencyMs = UInt32(Date().timeIntervalSince(start) * 1000)
        let provider = ProviderDetection.resolve(baseURL: options.openAIBaseURL, classHint: "openai")

        guard let http = response as? HTTPURLResponse else {
            throw Error.invalidResponse
        }
        if http.statusCode >= 300 {
            emit(buildEvent(
                provider: provider,
                model: request.model,
                endpoint: "chat.completions",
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
        let choices = (json["choices"] as? [[String: Any]] ?? []).compactMap { raw -> ChatChoice? in
            guard let msg = raw["message"] as? [String: Any],
                  let role = msg["role"] as? String,
                  let content = msg["content"] as? String else {
                return nil
            }
            return ChatChoice(
                message: ChatMessage(role: role, content: content),
                finishReason: raw["finish_reason"] as? String
            )
        }
        let usage = (json["usage"] as? [String: Any]).map { raw in
            ChatUsage(
                promptTokens: UInt32((raw["prompt_tokens"] as? Int) ?? 0),
                completionTokens: UInt32((raw["completion_tokens"] as? Int) ?? 0),
                totalTokens: UInt32((raw["total_tokens"] as? Int) ?? 0)
            )
        }

        emit(buildEvent(
            provider: provider,
            model: request.model,
            endpoint: "chat.completions",
            inputTokens: usage?.promptTokens ?? 0,
            outputTokens: usage?.completionTokens ?? 0,
            cachedTokens: 0,
            latencyMs: latencyMs,
            status: "success",
            attribution: attribution
        ))

        return ChatResponse(
            id: json["id"] as? String,
            model: json["model"] as? String,
            choices: choices,
            usage: usage
        )
    }
}
