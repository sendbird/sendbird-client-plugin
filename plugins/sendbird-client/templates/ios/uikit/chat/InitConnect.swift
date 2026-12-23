// source: https://sendbird.com/docs/chat/sdk/v4/ios/getting-started/send-first-message (verified 2026-06-09)
// Build-verified: InitParams / SendbirdChat.initialize / SendbirdChat.connect / sendUserMessage
// compile + link against SendbirdChatSDK (xcodebuild BUILD SUCCEEDED, 2026-06-09).
// SPM: https://github.com/sendbird/sendbird-chat-sdk-ios , product SendbirdChatSDK, from 4.0.0.
// App ID from env/build setting; session/access tokens are secrets — never hard-code.

import Foundation
import SendbirdChatSDK

// App ID: the SENDBIRD_APP_ID Info.plist key (set it to $(SENDBIRD_APP_ID) and define that build setting)
// works however the app is launched. The environment variable exists only when Xcode or a test runner
// launches the app, so it is a fallback for development.
private let appId: String = {
    if let value = Bundle.main.object(forInfoDictionaryKey: "SENDBIRD_APP_ID") as? String,
       !value.isEmpty, !value.hasPrefix("$(") {
        return value
    }
    return ProcessInfo.processInfo.environment["SENDBIRD_APP_ID"] ?? "YOUR_SENDBIRD_APP_ID"
}()

enum SendbirdChatBootstrap {
    // Call once at launch (e.g. application(_:didFinishLaunchingWithOptions:)).
    static func initialize() {
        let params = InitParams(applicationId: appId, isLocalCachingEnabled: true, needsSynchronous: false)
        SendbirdChat.initialize(params: params,
                                migrationStartHandler: { },
                                completionHandler: { error in
            if let error = error { print("Sendbird init failed: \(error)") }
        })
    }

    // Connect after init. For authenticated apps pass an access/session token:
    // SendbirdChat.connect(userId: userId, authToken: token) { ... }
    // Without a token this works only on a test app that allows sign-in without one; never in production, where anyone with the App ID could sign in as any user.
    static func connect(userId: String, completion: @escaping (User?) -> Void) {
        SendbirdChat.connect(userId: userId) { user, error in
            guard let user = user, error == nil else { completion(nil); return }
            completion(user)
        }
    }

    // Send a text message to an already-loaded GroupChannel.
    static func send(_ text: String, to channel: GroupChannel) {
        channel.sendUserMessage(text) { message, error in
            guard message != nil, error == nil else { return }
            // sent
        }
    }
}
