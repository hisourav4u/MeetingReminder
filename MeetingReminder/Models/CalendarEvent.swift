import Foundation

struct CalendarEvent: Identifiable, Codable {
    let id: String
    let summary: String
    let description: String?
    let startDate: Date
    let endDate: Date

    var minutesUntilStart: Int {
        max(0, Int(startDate.timeIntervalSinceNow / 60))
    }

    var formattedStartTime: String {
        let f = DateFormatter()
        f.dateFormat = "h:mm a"
        return f.string(from: startDate)
    }
}
