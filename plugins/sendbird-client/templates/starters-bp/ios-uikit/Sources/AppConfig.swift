// source: https://sendbird.com/docs/chat/sdk/v4/ios/application/authenticating-a-user/authentication
import Foundation

enum AppConfig {
    /// BP02: the App ID compiled into the bundle (Info.plist `SendbirdAppId`, filled from the
    /// `SENDBIRD_APP_ID` build setting in Config/Sendbird.xcconfig). Empty when it was not set;
    /// the sign-in screen reports that instead of the build failing.
    static let sendbirdAppId: String = {
        let value = Bundle.main.object(forInfoDictionaryKey: "SendbirdAppId") as? String ?? ""
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.hasPrefix("$(") ? "" : trimmed
    }()

    /// The test users the new-channel screen offers (Info.plist `SendbirdSampleUserIds`, filled from
    /// the `SENDBIRD_SAMPLE_USER_IDS` build setting in Config/Sendbird.xcconfig), comma-separated, for
    /// example sample-alice,sample-bob. Empty when it was not set. See Sources/SampleUsers.swift.
    static let sampleUserIds: [String] = {
        let value = Bundle.main.object(forInfoDictionaryKey: "SendbirdSampleUserIds") as? String ?? ""
        guard !value.trimmingCharacters(in: .whitespacesAndNewlines).hasPrefix("$(") else { return [] }
        return value.split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
    }()
}
