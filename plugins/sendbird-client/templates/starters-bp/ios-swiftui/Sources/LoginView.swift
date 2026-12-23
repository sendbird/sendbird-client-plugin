import SwiftUI

/// Sign-in screen for trying the app with test users: a user ID and that user's token (the plugin or
/// the Sendbird CLI makes both). Replace it with your own sign-in before production and call
/// `LoginService().onLoginSucceeded(userId:)` once it succeeds; the token then comes from your server
/// (Sources/TokenProvider.swift), and the app never holds the API token. The typed token is kept in
/// memory only, never stored or logged. With the token left empty, the app connects with the user ID
/// alone, which works only on an application that allows it; never allow that in production, where
/// anyone with the App ID could sign in as any user.
struct LoginView: View {
    let notice: String?
    @State private var userId = ""
    @State private var token = ""

    private var appIdMissing: Bool { AppConfig.sendbirdAppId.isEmpty }
    private var trimmed: String { userId.trimmingCharacters(in: .whitespacesAndNewlines) }

    var body: some View {
        NavigationView {
            Form {
                if appIdMissing {
                    // BP02: a missing App ID is reported here instead of failing the build.
                    Text("No App ID configured. Set SENDBIRD_APP_ID in Config/Sendbird.local.xcconfig and rebuild.")
                        .foregroundColor(.red)
                        .accessibilityIdentifier("sb_app_id_missing")
                }
                TextField("User ID", text: $userId)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                    .accessibilityIdentifier("sb_login_user_id")   // BP17
                    .onSubmit(signIn)
                // A test user's token, for trying the app (see the comment above the view).
                SecureField("Token (test users only)", text: $token)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                    .accessibilityIdentifier("sb_login_token")
                    .onSubmit(signIn)
                Button("Sign in", action: signIn)
                    .disabled(appIdMissing || trimmed.isEmpty)
                    .accessibilityIdentifier("sb_login_button")
                if let notice {
                    Text(notice).foregroundColor(.red)
                }
            }
            .navigationTitle("Sign in")
        }
        .navigationViewStyle(.stack)
    }

    private func signIn() {
        guard !appIdMissing, !trimmed.isEmpty else { return }
        // Your own sign-in goes here; on success, LoginService().onLoginSucceeded(userId: trimmed).
        // The sample passes the typed test-user token too; empty means "ask your server".
        LoginService().onLoginSucceeded(userId: trimmed, token: token)
    }
}
