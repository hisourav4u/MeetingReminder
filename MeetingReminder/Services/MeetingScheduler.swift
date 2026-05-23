import Foundation
import AppKit

@MainActor
class MeetingScheduler: ObservableObject {
    static let shared = MeetingScheduler()

    @Published var upcomingEvents: [CalendarEvent] = []
    @Published var isLoading = false
    @Published var lastError: String?

    private var pollTimer: Timer?
    private var scheduledIDs: Set<String> = []
    private let leadTime: TimeInterval = 5 * 60

    func start() {
        Task { await refresh() }
        pollTimer = Timer.scheduledTimer(withTimeInterval: 5 * 60, repeats: true) { [weak self] _ in
            Task { await self?.refresh() }
        }
    }

    func stop() {
        pollTimer?.invalidate()
        pollTimer = nil
        scheduledIDs.removeAll()
    }

    func restart() { stop(); start() }

    func testFlight() {
        let fake = CalendarEvent(
            id: "test-\(Date().timeIntervalSince1970)",
            summary: "Test Meeting",
            description: "This is a test flight!",
            startDate: Date().addingTimeInterval(5 * 60),
            endDate: Date().addingTimeInterval(35 * 60)
        )
        AirplaneOverlayWindow.show(for: fake)
    }

    private func refresh() async {
        isLoading = true
        lastError = nil
        defer { isLoading = false }
        do {
            let events = try await GoogleCalendarService.shared.fetchUpcomingEvents()
            upcomingEvents = events
            scheduleReminders(for: events)
        } catch {
            lastError = error.localizedDescription
        }
    }

    private func scheduleReminders(for events: [CalendarEvent]) {
        for event in events {
            guard !scheduledIDs.contains(event.id) else { continue }
            let fireTime = event.startDate.addingTimeInterval(-leadTime)
            let delay = fireTime.timeIntervalSinceNow
            guard delay > 0, delay < 6 * 3600 else { continue }

            scheduledIDs.insert(event.id)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
                self?.scheduledIDs.remove(event.id)
                AirplaneOverlayWindow.show(for: event)
            }
        }
    }
}
