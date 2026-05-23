import Foundation

@MainActor
class GoogleCalendarService {
    static let shared = GoogleCalendarService()

    private let baseURL = "https://www.googleapis.com/calendar/v3/calendars/primary/events"

    func fetchUpcomingEvents(hoursAhead: Int = 6, isRetry: Bool = false) async throws -> [CalendarEvent] {
        let token = try await GoogleAuthManager.shared.getValidAccessToken()

        let now   = Date()
        let later = now.addingTimeInterval(TimeInterval(hoursAhead * 3600))
        let iso   = ISO8601DateFormatter()
        iso.formatOptions = [.withInternetDateTime]

        var comps = URLComponents(string: baseURL)!
        comps.queryItems = [
            URLQueryItem(name: "timeMin",       value: iso.string(from: now)),
            URLQueryItem(name: "timeMax",       value: iso.string(from: later)),
            URLQueryItem(name: "singleEvents",  value: "true"),
            URLQueryItem(name: "orderBy",       value: "startTime"),
            URLQueryItem(name: "maxResults",    value: "20"),
        ]

        var req = URLRequest(url: comps.url!)
        req.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")

        let (data, response) = try await URLSession.shared.data(for: req)

        if let http = response as? HTTPURLResponse, http.statusCode == 401 {
            guard !isRetry else { throw URLError(.userAuthenticationRequired) }
            try await GoogleAuthManager.shared.refreshAccessToken()
            return try await fetchUpcomingEvents(hoursAhead: hoursAhead, isRetry: true)
        }

        let decoded = try JSONDecoder().decode(CalendarResponse.self, from: data)
        return decoded.items?.compactMap { $0.asCalendarEvent() } ?? []
    }
}

// MARK: - API response types (private)

private struct CalendarResponse: Decodable {
    let items: [EventItem]?

    struct EventItem: Decodable {
        let id: String
        let summary: String?
        let description: String?
        let start: EventTime?
        let end: EventTime?

        struct EventTime: Decodable {
            let dateTime: String?
            let date: String?
        }

        func asCalendarEvent() -> CalendarEvent? {
            guard let startStr = start?.dateTime ?? start?.date else { return nil }
            guard let startDate = parseDate(startStr) else { return nil }

            let endStr  = end?.dateTime ?? end?.date ?? ""
            let endDate = parseDate(endStr) ?? startDate.addingTimeInterval(3600)

            return CalendarEvent(
                id: id,
                summary: summary ?? "Untitled Meeting",
                description: description,
                startDate: startDate,
                endDate: endDate
            )
        }
    }
}

private func parseDate(_ string: String) -> Date? {
    let iso = ISO8601DateFormatter()
    for options: ISO8601DateFormatter.Options in [
        [.withInternetDateTime, .withFractionalSeconds],
        [.withInternetDateTime],
        [.withFullDate]
    ] {
        iso.formatOptions = options
        if let date = iso.date(from: string) { return date }
    }
    return nil
}
