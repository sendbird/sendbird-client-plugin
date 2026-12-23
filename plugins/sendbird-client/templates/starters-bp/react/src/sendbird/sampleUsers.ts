// source: https://github.com/sendbird/sendbird-uikit-react/blob/v3.19.1/src/lib/Sendbird/types.ts (SendbirdProviderProps.userListQuery, UserListQuery)
// source: https://github.com/sendbird/sendbird-uikit-react/blob/v3.19.1/src/modules/CreateChannel/components/InviteUsers/index.tsx
//
// The users the new-channel screen offers. Without this, UIKit asks Sendbird for the application's
// whole user list, which a Sendbird app blocks for client apps by default (and should keep blocked:
// anyone with the App ID could list every user). The sample offers the test users in
// VITE_SENDBIRD_SAMPLE_USER_IDS instead. In production, list the people a user may chat with from your
// own server (friends, sellers, agents).
import type { User } from '@sendbird/chat';
import type { SendbirdProviderProps } from '@sendbird/uikit-react/SendbirdProvider';
import { SAMPLE_USER_IDS } from './config';

type UserListQuery = ReturnType<NonNullable<SendbirdProviderProps['userListQuery']>>;

// The list keeps the signed-in user: UIKit leaves that user out when it draws the list, and keeps the
// Create button disabled until another user is picked only when the list has more than one entry.
export function sampleUserListQuery(): UserListQuery {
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
      // UIKit reads userId, nickname, and profileUrl of each entry to draw the list.
      return SAMPLE_USER_IDS.map(
        (id) => ({ userId: id, nickname: id, profileUrl: '' }) as unknown as User,
      );
    },
  };
}
