import Foundation

public enum LocalInboxTextFilter {
    public static func matches(_ text: String, query: String) -> Bool {
        query.isEmpty || text.range(of: query, options: .caseInsensitive) != nil
    }

    public static func filter<Item>(items: [Item], query: String, text: (Item) -> String) -> [Item] {
        guard !query.isEmpty else { return items }
        return items.filter { matches(text($0), query: query) }
    }
}
