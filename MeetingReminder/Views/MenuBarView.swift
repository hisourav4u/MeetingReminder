import SwiftUI

struct MenuBarView: View {
    @ObservedObject private var auth      = GoogleAuthManager.shared
    @ObservedObject private var scheduler = MeetingScheduler.shared
    @State private var showSetup = false

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider()
            if showSetup {
                CredentialsSetupView(isPresented: $showSetup)
            } else if !auth.isSignedIn {
                notSignedInView
            } else {
                signedInView
            }
        }
        .frame(width: 300)
    }

    // MARK: - Header

    private var header: some View {
        HStack {
            Text("✈️ Meeting Reminder")
                .font(.headline)
            Spacer()
            if scheduler.isLoading {
                ProgressView()
                    .scaleEffect(0.6)
                    .frame(width: 16, height: 16)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
    }

    // MARK: - Not signed in

    private var notSignedInView: some View {
        VStack(spacing: 14) {
            Text("Connect Google Calendar to receive airplane alerts 5 minutes before each meeting.")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
            Button("Set Up Google Calendar") { showSetup = true }
                .buttonStyle(.borderedProminent)
            Button("Test ✈️ Animation") { scheduler.testFlight() }
                .font(.subheadline)
                .buttonStyle(.plain)
                .foregroundColor(.accentColor)
        }
        .padding(20)
        .frame(maxWidth: .infinity)
    }

    // MARK: - Signed in

    private var signedInView: some View {
        VStack(spacing: 0) {
            if scheduler.upcomingEvents.isEmpty && !scheduler.isLoading {
                emptyEventsView
            } else {
                eventsList
            }
            Divider()
            footer
        }
    }

    private var emptyEventsView: some View {
        VStack(spacing: 6) {
            Text("🎉 No upcoming meetings")
                .font(.subheadline)
                .foregroundColor(.secondary)
            Text("Polls every 5 min")
                .font(.caption2)
                .foregroundColor(.secondary.opacity(0.6))
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 28)
    }

    private var eventsList: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(scheduler.upcomingEvents) { event in
                    EventRow(event: event)
                    Divider().padding(.leading, 16)
                }
            }
        }
        .frame(maxHeight: 260)
    }

    private var footer: some View {
        HStack {
            Group {
                if let err = scheduler.lastError {
                    Text(err).foregroundColor(.red)
                } else {
                    Text("● Watching calendar").foregroundColor(.green)
                }
            }
            .font(.caption)
            .lineLimit(1)

            Spacer()

            Button("Test ✈️") { scheduler.testFlight() }
                .font(.caption)
                .buttonStyle(.plain)
                .foregroundColor(.accentColor)

            Text("·").foregroundColor(.secondary).font(.caption)

            Button("Sign Out") {
                auth.signOut()
                scheduler.stop()
            }
            .font(.caption)
            .buttonStyle(.plain)
            .foregroundColor(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}

// MARK: - EventRow

struct EventRow: View {
    let event: CalendarEvent

    var body: some View {
        HStack(spacing: 10) {
            VStack(spacing: 1) {
                Text(event.formattedStartTime)
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                if event.minutesUntilStart <= 60 {
                    Text("in \(event.minutesUntilStart)m")
                        .font(.system(size: 10))
                        .foregroundColor(event.minutesUntilStart <= 10 ? .red : .secondary)
                }
            }
            .frame(width: 52)

            RoundedRectangle(cornerRadius: 1)
                .fill(event.minutesUntilStart <= 10 ? Color.red : Color.accentColor)
                .frame(width: 2, height: 40)

            VStack(alignment: .leading, spacing: 3) {
                Text(event.summary)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                if let desc = event.description, !desc.isEmpty {
                    Text(desc)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                        .lineLimit(2)
                }
            }
            Spacer()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 9)
    }
}
