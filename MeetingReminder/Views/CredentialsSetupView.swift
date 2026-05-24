import SwiftUI

struct CredentialsSetupView: View {
    @Binding var isPresented: Bool
    @ObservedObject private var auth = GoogleAuthManager.shared

    @State private var clientID     = ""
    @State private var clientSecret = ""
    @State private var isSigningIn  = false
    @State private var errorMessage: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Button { isPresented = false } label: {
                    Image(systemName: "chevron.left")
                        .imageScale(.medium)
                }
                .buttonStyle(.plain)
                Text("Google Calendar Setup")
                    .font(.headline)
            }

            helpText

            VStack(alignment: .leading, spacing: 8) {
                label("Client ID")
                TextField("xxxx.apps.googleusercontent.com", text: $clientID)
                    .textFieldStyle(.roundedBorder)

                label("Client Secret")
                SecureField("client secret", text: $clientSecret)
                    .textFieldStyle(.roundedBorder)
            }

            if let err = errorMessage {
                Text(err)
                    .font(.caption)
                    .foregroundColor(.red)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button(action: signIn) {
                if isSigningIn {
                    HStack(spacing: 6) {
                        ProgressView().scaleEffect(0.65)
                        Text("Waiting for browser…")
                    }
                } else {
                    Label("Sign in with Google", systemImage: "globe")
                }
            }
            .buttonStyle(.borderedProminent)
            .disabled(clientID.isEmpty || clientSecret.isEmpty || isSigningIn)
            .frame(maxWidth: .infinity)
        }
        .padding(16)
        .onAppear {
            clientID     = auth.clientID
            clientSecret = auth.clientSecret
        }
    }

    private var helpText: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text("How to get credentials:")
                .font(.caption.bold())
            Text("1. Go to console.cloud.google.com\n2. Create a project → Enable Google Calendar API\n3. Credentials → Create → OAuth client ID → Desktop app\n4. Copy the Client ID and Secret here")
                .font(.caption)
                .foregroundColor(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(10)
        .background(Color.secondary.opacity(0.08).cornerRadius(8))
    }

    private func label(_ text: String) -> some View {
        Text(text).font(.caption.bold())
    }

    private func signIn() {
        auth.clientID     = clientID
        auth.clientSecret = clientSecret
        isSigningIn  = true
        errorMessage = nil

        Task {
            do {
                try await auth.signIn()
                isPresented = false
                MeetingScheduler.shared.restart()
            } catch {
                errorMessage = error.localizedDescription
            }
            isSigningIn = false
        }
    }
}
