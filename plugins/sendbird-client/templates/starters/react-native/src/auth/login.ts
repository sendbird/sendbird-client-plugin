// The app's own sign-in. Sendbird connects here after your sign-in succeeds, with that user ID
// and, when given, the test user's token; in production the token comes from your server.
// Sendbird disconnects in onLogout.
export async function onLoginSucceeded(userId: string, token?: string): Promise<void> {
  // Sendbird connect goes here.
  void userId;
  void token;
}

export async function onLogout(): Promise<void> {
  // Sendbird disconnect goes here.
}
