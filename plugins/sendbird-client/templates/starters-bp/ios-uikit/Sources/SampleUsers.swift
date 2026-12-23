// source: https://github.com/sendbird/sendbird-uikit-ios/blob/3.36.1/Sources/ViewModel/SelectUser/CreateChannel/SBUCreateChannelViewModel.swift#L83-L160 (a users list replaces ApplicationUserListQuery)
// source: https://github.com/sendbird/sendbird-uikit-ios/blob/3.36.1/Sources/Model/SBUUser.swift#L36
// source: SendbirdUIKit.xcframework 3.36.1 (sendbird-uikit-ios-spm), SendbirdUIKit.swiftmodule/arm64-apple-ios.swiftinterface: SBUUser.init(userId:nickname:profileURL:)
//
// The users the new-channel screen offers (ChannelListViewController in Sources/ChannelScreens.swift
// hands them to UIKit). Without this, UIKit asks Sendbird for the application's whole user list
// (ApplicationUserListQuery), which a Sendbird app blocks for client apps by default, and it should
// stay blocked: anyone with the App ID could list every user. The sample offers the test users in
// SENDBIRD_SAMPLE_USER_IDS instead; with none set, the list is empty. In production, list the people
// a user may chat with from your own server (friends, sellers, agents).
import SendbirdUIKit

enum SampleUsers {
    /// The test users to offer, without the signed-in user.
    static func list(excluding signedInUserId: String?) -> [SBUUser] {
        AppConfig.sampleUserIds
            .filter { $0 != signedInUserId }
            .map { SBUUser(userId: $0, nickname: $0) }
    }
}
