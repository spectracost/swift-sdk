import Foundation

/// Entry point for the Spectracost Swift SDK.
public final class Spectracost: @unchecked Sendable {
    /// Options for constructing a client.
    public struct Options: Sendable {
        public var apiKey: String
        public var endpoint: String
        public var openAIAPIKey: String?
        public var openAIBaseURL: String?
        public var anthropicAPIKey: String?
        public var anthropicBaseURL: String?
        public var team: String?
        public var service: String?
        public var feature: String?
        public var environment: String?
        public var customerID: String?
        public var tags: [String: String]

        public init(
            apiKey: String,
            endpoint: String = "https://spectracost.com/ingest",
            openAIAPIKey: String? = nil,
            openAIBaseURL: String? = nil,
            anthropicAPIKey: String? = nil,
            anthropicBaseURL: String? = nil,
            team: String? = nil,
            service: String? = nil,
            feature: String? = nil,
            environment: String? = nil,
            customerID: String? = nil,
            tags: [String: String] = [:]
        ) {
            self.apiKey = apiKey
            self.endpoint = endpoint
            self.openAIAPIKey = openAIAPIKey
            self.openAIBaseURL = openAIBaseURL
            self.anthropicAPIKey = anthropicAPIKey
            self.anthropicBaseURL = anthropicBaseURL
            self.team = team
            self.service = service
            self.feature = feature
            self.environment = environment
            self.customerID = customerID
            self.tags = tags
        }
    }

    /// Per-call attribution override.
    public struct Attribution: Sendable {
        public var team: String?
        public var service: String?
        public var feature: String?
        public var environment: String?
        public var customerID: String?

        public init(
            team: String? = nil,
            service: String? = nil,
            feature: String? = nil,
            environment: String? = nil,
            customerID: String? = nil
        ) {
            self.team = team
            self.service = service
            self.feature = feature
            self.environment = environment
            self.customerID = customerID
        }
    }

    public enum Error: Swift.Error, Sendable {
        case missingCredential(String)
        case providerError(status: Int, body: String)
        case invalidResponse
    }

    public let options: Options
    internal let urlSession: URLSession
    internal let transport: Transport

    public init(options: Options, urlSession: URLSession = .shared) {
        precondition(!options.apiKey.isEmpty, "Spectracost: options.apiKey must not be empty")
        self.options = options
        self.urlSession = urlSession
        self.transport = Transport(
            endpoint: options.endpoint,
            apiKey: options.apiKey,
            session: urlSession
        )
    }

    // MARK: - Event construction

    func buildEvent(
        provider: String,
        model: String,
        endpoint: String,
        inputTokens: UInt32,
        outputTokens: UInt32,
        cachedTokens: UInt32,
        latencyMs: UInt32,
        status: String,
        attribution: Attribution?
    ) -> UsageEvent {
        let pick: (String?, String?) -> String = { override, fallback in
            override ?? fallback ?? ""
        }
        return UsageEvent(
            id: UUID().uuidString,
            timestamp: ISO8601DateFormatter.default.string(from: Date()),
            provider: provider,
            model: model,
            endpoint: endpoint,
            inputTokens: inputTokens,
            outputTokens: outputTokens,
            totalTokens: inputTokens + outputTokens,
            cachedTokens: cachedTokens,
            latencyMs: latencyMs,
            status: status,
            team: pick(attribution?.team, options.team),
            service: pick(attribution?.service, options.service),
            feature: pick(attribution?.feature, options.feature),
            environment: pick(attribution?.environment, options.environment ?? "production"),
            customerID: pick(attribution?.customerID, options.customerID),
            tags: options.tags
        )
    }

    func emit(_ event: UsageEvent) {
        transport.enqueue(event)
    }
}

// MARK: - Provider detection

internal enum ProviderDetection {
    private static let hosts: [(String, String)] = [
        ("api.openai.com", "openai"),
        ("api.anthropic.com", "anthropic"),
        ("generativelanguage.googleapis.com", "google"),
        ("api.cohere.com", "cohere"),
        ("api.deepseek.com", "deepseek"),
        ("api.groq.com", "groq"),
        ("api.together.xyz", "together"),
        ("api.mistral.ai", "mistral"),
        ("api.x.ai", "xai"),
        ("openrouter.ai", "openrouter"),
        ("api.fireworks.ai", "fireworks"),
    ]

    static func resolve(baseURL: String?, classHint: String) -> String {
        if let url = baseURL {
            if let p = providerFromProxyPath(url) {
                return p
            }
            if let p = providerFromHost(url) {
                return p
            }
        }
        return classHint
    }

    static func providerFromProxyPath(_ url: String) -> String? {
        let marker = "/proxy/v1/"
        guard let range = url.range(of: marker) else { return nil }
        let tail = url[range.upperBound...]
        for segment in tail.split(separator: "/") {
            if segment.hasPrefix("sprc_") {
                return nil
            }
            return String(segment)
        }
        return nil
    }

    static func providerFromHost(_ url: String) -> String? {
        guard let parsed = URL(string: url), let host = parsed.host?.lowercased() else {
            return nil
        }
        for (known, name) in hosts {
            if host == known || host.hasSuffix(".\(known)") {
                return name
            }
        }
        return nil
    }
}

extension ISO8601DateFormatter {
    fileprivate static let `default`: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
}
