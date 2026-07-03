import Foundation

enum CleanupError: LocalizedError {
    case http(Int, String)
    case emptyResponse

    var errorDescription: String? {
        switch self {
        case .http(let code, let body): return "Gemini returned HTTP \(code): \(body)"
        case .emptyResponse: return "Gemini returned no text."
        }
    }
}

/// Gemini 3.5 Flash text cleanup.
/// POST https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash:generateContent
enum GeminiClient {
    static func clean(transcript: String, instructions: String, apiKey: String) async throws -> String {
        let url = URL(string: "https://generativelanguage.googleapis.com/v1beta/models/gemini-3.5-flash:generateContent")!
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.timeoutInterval = 30
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")

        let payload: [String: Any] = [
            "system_instruction": ["parts": [["text": instructions]]],
            "contents": [["role": "user", "parts": [["text": transcript]]]],
            "generationConfig": [
                "temperature": 0.2,
                // Cleanup needs no reasoning; minimal thinking = fastest response.
                "thinkingConfig": ["thinkingLevel": "minimal"],
            ],
        ]
        request.httpBody = try JSONSerialization.data(withJSONObject: payload)

        let (data, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse else { throw CleanupError.emptyResponse }
        guard http.statusCode == 200 else {
            let snippet = String(data: data.prefix(300), encoding: .utf8) ?? ""
            throw CleanupError.http(http.statusCode, snippet)
        }

        struct Response: Decodable {
            struct Candidate: Decodable { let content: Content? }
            struct Content: Decodable { let parts: [Part]? }
            struct Part: Decodable {
                let text: String?
                let thought: Bool?
            }
            let candidates: [Candidate]?
        }

        let decoded = try JSONDecoder().decode(Response.self, from: data)
        let text = (decoded.candidates?.first?.content?.parts ?? [])
            .filter { $0.thought != true }
            .compactMap(\.text)
            .joined()
            .trimmingCharacters(in: .whitespacesAndNewlines)

        guard !text.isEmpty else { throw CleanupError.emptyResponse }
        return text
    }
}
