import Foundation
import Testing
@testable import Spectracost

@Suite struct ProviderDetectionTests {
    @Test func byHost() {
        #expect(
            ProviderDetection.resolve(baseURL: "https://api.groq.com/openai/v1", classHint: "openai")
            == "groq"
        )
        #expect(
            ProviderDetection.resolve(baseURL: "https://api.openai.com/v1", classHint: "openai")
            == "openai"
        )
        #expect(
            ProviderDetection.resolve(baseURL: "https://api.anthropic.com", classHint: "anthropic")
            == "anthropic"
        )
        #expect(
            ProviderDetection.resolve(baseURL: "https://api.deepseek.com/v1", classHint: "openai")
            == "deepseek"
        )
    }

    @Test func byProxyPath() {
        #expect(
            ProviderDetection.resolve(
                baseURL: "https://spectracost.com/proxy/v1/deepseek/v1",
                classHint: "openai"
            ) == "deepseek"
        )
    }

    @Test func proxyPathSkipsSprcSegment() {
        #expect(
            ProviderDetection.resolve(
                baseURL: "https://spectracost.com/proxy/v1/together/sprc_abc/v1",
                classHint: "openai"
            ) == "together"
        )
    }

    @Test func fallsBackToClassHint() {
        #expect(ProviderDetection.resolve(baseURL: nil, classHint: "anthropic") == "anthropic")
    }
}

@Suite struct UsageEventSerializationTests {
    @Test func omitsEmptyAndZeroFields() throws {
        let event = UsageEvent(
            id: "test-id",
            timestamp: "2026-04-14T00:00:00.000Z",
            provider: "openai",
            model: "gpt-4o-mini",
            endpoint: "chat.completions",
            inputTokens: 120,
            outputTokens: 45,
            totalTokens: 165,
            cachedTokens: 0,
            latencyMs: 500,
            status: "success",
            team: "search",
            service: "",
            feature: "",
            environment: "production",
            customerID: "",
            tags: [:]
        )
        let data = try JSONEncoder().encode(event)
        let json = try JSONSerialization.jsonObject(with: data) as! [String: Any]

        #expect((json["provider"] as? String) == "openai")
        #expect((json["model"] as? String) == "gpt-4o-mini")
        #expect((json["input_tokens"] as? Int) == 120)
        #expect((json["output_tokens"] as? Int) == 45)
        #expect((json["total_tokens"] as? Int) == 165)
        #expect((json["team"] as? String) == "search")
        #expect((json["environment"] as? String) == "production")
        #expect(json["service"] == nil, "empty service should be omitted")
        #expect(json["cached_tokens"] == nil, "zero cached_tokens should be omitted")
    }
}
