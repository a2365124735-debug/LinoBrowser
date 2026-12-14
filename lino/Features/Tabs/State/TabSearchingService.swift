import SwiftData
import SwiftUI

// MARK: - Tab Searching Providing

protocol TabSearchingProviding {
    func search(
        _ text: String,
        activeContainer: TabContainer?,
        modelContext: ModelContext
    ) -> [Tab]
}

// MARK: - Tab Searching Service

final class TabSearchingService: TabSearchingProviding {
    func search(
        _ text: String,
        activeContainer: TabContainer? = nil,
        modelContext: ModelContext
    ) -> [Tab] {
        guard let activeContainer else { return [] }
        let trimmedText = text.trimmingCharacters(in: .whitespaces)
        let now = Date()

        if trimmedText.isEmpty {
            return activeContainer.tabs
                .sorted { ($0.lastAccessedAt ?? .distantPast) > ($1.lastAccessedAt ?? .distantPast) }
                .prefix(40)
                .map { $0 }
        }

        let lowerQuery = trimmedText.lowercased()
        var scored: [(tab: Tab, score: Double)] = []
        scored.reserveCapacity(min(activeContainer.tabs.count, 40))

        for tab in activeContainer.tabs {
            let lowerTitle = tab.title.lowercased()
            let lowerURL = tab.urlString.lowercased()
            let match = max(scoreField(lowerTitle, query: lowerQuery), scoreField(lowerURL, query: lowerQuery))
            guard match > 0 else { continue }

            let timeInterval = tab.lastAccessedAt.map { now.timeIntervalSince($0) } ?? 1_000_000
            let recencyBoost = max(0, 1_000_000 - timeInterval)
            scored.append((tab, Double(match * 1000) + recencyBoost))
        }

        scored.sort { $0.score > $1.score }
        if scored.count > 40 {
            return scored.prefix(40).map(\.tab)
        }
        return scored.map(\.tab)
    }

    private func scoreField(_ field: String, query: String) -> Int {
        if field == query { return 100 }
        if field.hasPrefix(query) { return 90 }
        if field.contains(query) { return 75 }
        if !field.isEmpty, query.contains(field) { return 50 }
        return 0
    }
}
