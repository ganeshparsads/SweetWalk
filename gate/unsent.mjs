// Why an email to the owner didn't go. Whatever went wrong is told as one of these words and nothing else, because the raw error can have the key, the address or a stranger's text in it.
/** What each word means, for the owner. */
export const WHY = {
  connection: "Swytchcode has no Gmail account for the server to send from. docs/alerts.md says how to connect one, and that the connection on your own computer doesn't count.",
  key: "Swytchcode doesn't take the key in MAIL_TOKEN.",
  address: "What's in ALERT_TO isn't one email address.",
  rule: 'A rule of the project in mail/ stopped it. It allows 40 a day.',
  gmail: "Gmail answered, and didn't take it.",
  away: "Swytchcode's program couldn't reach Gmail.",
  slow: "It took longer than 30 seconds, so nobody knows whether it went.",
  start: "The container that sends it didn't start.",
  other: 'Nobody knows why.',
};
/** An email that didn't go. `why` is one of the words above, whatever it's handed. */
export class Unsent extends Error {
  constructor(why) { super("The email didn't go"); this.why = Object.hasOwn(WHY, why ?? '') ? why : 'other'; }
}
/** The word for whatever was thrown. */
export const whyOf = e => e instanceof Unsent ? e.why : 'other';
