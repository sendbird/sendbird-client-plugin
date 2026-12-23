// The app's own sign-in calls these. Sendbird connects after onLoginSucceeded and disconnects in
// onLogout; both go through the one app-wide session in ./session.ts.
import { signIn, signOut } from './session';

// token: only the sample sign-in screen passes one (a test user's token). Your own sign-in calls
// onLoginSucceeded(userId), and the token then comes from your server (./token.ts).
export async function onLoginSucceeded(userId: string, token?: string): Promise<void> {
  await signIn(userId, token);
}

export async function onLogout(): Promise<void> {
  await signOut();
}
