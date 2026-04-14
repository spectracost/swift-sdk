import Foundation

/// Wire format matching `sdk/SPEC.md`. Field names use snake_case over JSON
/// to stay compatible with Python, Node, Go, and Rust SDKs.
struct UsageEvent: Codable {
    let id: String
    let timestamp: String
    let provider: String
    let model: String
    let endpoint: String
    let inputTokens: UInt32
    let outputTokens: UInt32
    let totalTokens: UInt32
    let cachedTokens: UInt32
    let latencyMs: UInt32
    let status: String
    let team: String
    let service: String
    let feature: String
    let environment: String
    let customerID: String
    let tags: [String: String]

    enum CodingKeys: String, CodingKey {
        case id
        case timestamp
        case provider
        case model
        case endpoint
        case inputTokens = "input_tokens"
        case outputTokens = "output_tokens"
        case totalTokens = "total_tokens"
        case cachedTokens = "cached_tokens"
        case latencyMs = "latency_ms"
        case status
        case team
        case service
        case feature
        case environment
        case customerID = "customer_id"
        case tags
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(id, forKey: .id)
        try c.encode(timestamp, forKey: .timestamp)
        try c.encode(provider, forKey: .provider)
        try c.encode(model, forKey: .model)
        try c.encode(endpoint, forKey: .endpoint)
        try c.encode(inputTokens, forKey: .inputTokens)
        try c.encode(outputTokens, forKey: .outputTokens)
        try c.encode(totalTokens, forKey: .totalTokens)
        if cachedTokens > 0 {
            try c.encode(cachedTokens, forKey: .cachedTokens)
        }
        try c.encode(latencyMs, forKey: .latencyMs)
        try c.encode(status, forKey: .status)
        if !team.isEmpty { try c.encode(team, forKey: .team) }
        if !service.isEmpty { try c.encode(service, forKey: .service) }
        if !feature.isEmpty { try c.encode(feature, forKey: .feature) }
        if !environment.isEmpty { try c.encode(environment, forKey: .environment) }
        if !customerID.isEmpty { try c.encode(customerID, forKey: .customerID) }
        if !tags.isEmpty { try c.encode(tags, forKey: .tags) }
    }
}
