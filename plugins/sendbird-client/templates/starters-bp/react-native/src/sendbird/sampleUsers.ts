// source: https://github.com/sendbird/sendbird-uikit-react-native/blob/v3.12.10/packages/uikit-react-native/src/domain/groupChannelUserList/types.ts#L13-L25 (GroupChannelCreateProps, queryCreator)
// source: https://github.com/sendbird/sendbird-uikit-react-native/blob/v3.12.10/packages/uikit-react-native/src/fragments/createGroupChannelCreateFragment.tsx#L41-L45 (with a queryCreator, each user needs nickname and profileUrl)
// source: https://github.com/sendbird/sendbird-uikit-react-native/blob/v3.12.10/packages/uikit-chat-hooks/src/common/useUserList.ts#L8-L15 (without a queryCreator: createApplicationUserListQuery)
// source: https://github.com/sendbird/sendbird-uikit-react-native/blob/v3.12.10/packages/uikit-chat-hooks/src/types.ts#L22-L26 (CustomQueryInterface)
//
// The users the new-channel screen offers. Without a queryCreator, UIKit asks Sendbird for the
// application's whole user list, which a Sendbird app blocks for client apps by default (and should
// keep blocked: anyone with the App ID could list every user). The sample offers the test users in
// app.json `sendbirdSampleUserIds` instead. In production, list the people a user may chat with from
// your own server (friends, sellers, agents).
import type { GroupChannelCreateProps } from '@sendbird/uikit-react-native';
import { SAMPLE_USER_IDS } from './config';

/** UIKit draws each row from userId, nickname, and profileUrl. */
export type SampleUser = { userId: string; nickname: string; profileUrl: string };

type SampleUserQuery = ReturnType<NonNullable<GroupChannelCreateProps<SampleUser>['Fragment']['queryCreator']>>;

/** One page with every test user except the signed-in one. */
export function createSampleUserQuery(signedInUserId: string | undefined): SampleUserQuery {
  let hasNext = true;
  return {
    get hasNext() {
      return hasNext;
    },
    get isLoading() {
      return false;
    },
    async next() {
      hasNext = false;
      return SAMPLE_USER_IDS.filter((id) => id !== signedInUserId).map((userId) => ({
        userId,
        nickname: userId,
        profileUrl: '',
      }));
    },
  };
}
