# Spectracost Swift SDK

AI cost observability for Swift apps — iOS, macOS, tvOS, watchOS.

```swift
// Package.swift
dependencies: [
    .package(url: "https://github.com/spectracost/swift-sdk", from: "0.1.0"),
]
```

## OpenAI

```swift
import Spectracost

let sc = Spectracost(options: .init(
    apiKey: "sprc_...",
    openAIAPIKey: "sk-...",
    team: "search"
))

let response = try await sc.openAIChat(.init(
    model: "gpt-4o-mini",
    messages: [.init(role: "user", content: "Say hello!")],
    maxTokens: 50
))
print(response.firstMessage ?? "")
```

## Anthropic

```swift
import Spectracost

let sc = Spectracost(options: .init(
    apiKey: "sprc_...",
    anthropicAPIKey: "sk-ant-...",
    team: "support"
))

let response = try await sc.anthropicMessages(.init(
    model: "claude-haiku-4-5-20251001",
    maxTokens: 50,
    messages: [.init(role: "user", content: "Say hello!")]
))
print(response.firstText ?? "")
```

## License

MIT
