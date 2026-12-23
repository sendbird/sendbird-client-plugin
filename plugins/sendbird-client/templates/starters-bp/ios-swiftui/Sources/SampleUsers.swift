// source: https://github.com/sendbird/sendbird-swiftui-ios/blob/1.2.2/Sources/SwiftUI/KeyFunctions/GroupChannelList/GroupChannelListView+SubViewBuilder.swift#L27-L36 (GroupChannelListView.createChannelView(_:))
// source: https://github.com/sendbird/sendbird-swiftui-ios/blob/1.2.2/Sources/SwiftUI/KeyFunctions/CreateGroupChannel/CreateGroupChannelViewProvider.swift#L45-L55 (CreateGroupChannelViewProvider.init(customUsers:type:))
// source: https://github.com/sendbird/sendbird-swiftui-ios/blob/1.2.2/Sources/SwiftUI/KeyFunctions/CreateGroupChannel/CreateGroupChannelView.swift#L62-L97 (CreateGroupChannelView.init(provider:headerItem:listItem:) hands customUsers to the view controller)
// source: https://github.com/sendbird/sendbird-uikit-ios/blob/3.36.1/Sources/ViewModel/SelectUser/CreateChannel/SBUCreateChannelViewModel.swift#L83-L160 (a users list replaces ApplicationUserListQuery)
// source: SendbirdSwiftUI.xcframework 1.2.2 (sendbird-swiftui-ios release asset), SendbirdSwiftUI.swiftmodule/arm64-apple-ios.swiftinterface: GroupChannelListView.createChannelView(_:), CreateGroupChannelViewBuilder, CreateGroupChannelView.init(provider:headerItem:listItem:), CreateGroupChannelViewProvider.init(customUsers:type:), SBUUser.init(userId:nickname:profileURL:)
//
// The users the new-channel screen offers (ChannelListScreen in Sources/HomeView.swift hands them to
// the Sendbird view). Without this, the Sendbird view asks Sendbird for the application's whole user
// list (ApplicationUserListQuery), which a Sendbird app blocks for client apps by default, and it
// should stay blocked: anyone with the App ID could list every user. The sample offers the test users
// in SENDBIRD_SAMPLE_USER_IDS instead; with none set, the list is empty. In production, list the
// people a user may chat with from your own server (friends, sellers, agents).
import SendbirdSwiftUI

enum SampleUsers {
    /// The test users to offer, without the signed-in user.
    static func list(excluding signedInUserId: String?) -> [SBUUser] {
        AppConfig.sampleUserIds
            .filter { $0 != signedInUserId }
            .map { SBUUser(userId: $0, nickname: $0) }
    }

    /// The new-channel screen with the test users, for GroupChannelListView.createChannelView.
    static func createChannelView(signedInUserId: String, type: ChannelCreationType) -> CreateGroupChannelView {
        CreateGroupChannelView(
            provider: CreateGroupChannelViewProvider(customUsers: list(excluding: signedInUserId), type: type)
        )
    }
}
