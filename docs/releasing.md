# From main to a tester's phone

Every change on `main` goes to our testers by itself. Xcode Cloud, Apple's own build service, makes the app, signs it and hands it to TestFlight. Nobody presses a button, and nobody holds a key.

It reaches our own group in TestFlight and nobody else. What Xcode Cloud makes is marked for that, and Apple takes it for nothing else. An app for outside testers, App Review or the App Store is [made by hand](#to-the-app-store), and nothing but a person can send one.

## What happens

1. **Somebody pushes to `main`.** Apple takes a fresh copy of that commit. If the next push comes before this one is done, the newer one takes over.
2. **[The first script](../ios/ci_scripts/ci_pre_xcodebuild.sh) runs before anything is built.** Is this `main`, and not a pull request, a tag or another branch? Will Apple take the number? [Does the helper that's live understand this app?](#the-helper-goes-first) Is the project in the repo the one that `ios/project.yml` makes? Then it runs `npm test` and `swift test`, and one that's red ends it. Only when all of it is green does it write down the helper's address and keys for the app.
3. **Xcode builds the app, and [the last step of that](../ios/ci_scripts/built.sh) looks at it.** It has to be our app, with the right version, number, commit and settings. The pages that are only for us, the tests' key and the address of somebody's computer can't be in it. A wrong app ends the build, so there's nothing to upload.
4. **Apple signs it and takes it to TestFlight,** marked for internal testers only.
5. **[The last script](../ios/ci_scripts/ci_post_xcodebuild.sh) looks at what Apple signed.** It has to be the same app, with no new rights and with that mark. Only then does the group get it. TestFlight says which commit it was made from.

GitHub runs the same checks for every push and pull request, except for the app's own tests, which need a Mac. And Apple doesn't wait for GitHub. So a release runs them again itself, on the commit that goes out.

Apple uploads what comes out of a build even when the script after it ends red. Another team saw that happen. So what must never leave is caught in step 3. What step 5 stops is at Apple by then, and reaches no tester.

## Who could do harm

- **Why Apple signs, and not GitHub.** To sign at GitHub, the repo would need a key to our Apple account. Everybody who can push can change a workflow, and a changed workflow can read every secret the repo has. Here there's no such key. Nothing in the repo, at GitHub or in a log can sign or upload.
- **Somebody who can push to `main`.** They can change the app, the tests and these scripts. So they can put an app on our testers' phones, and get at the helper's keys. They can't get at Apple's keys or send a build beyond our group, because both are settled at Apple. What stops them is a rule that a second person has to agree, [once the repo can have one](#the-repos-owner-once-its-public).
- **A stranger's pull request.** Once the repo is public, anybody can open one. Apple starts for `main` only, and the scripts look again. That setting is the lock, because a stranger could change the scripts in their own copy. At GitHub their code gets no secret and may only read.
- **A tool that was tampered with.** Everything we fetch has one version and one hash, and no package may run a script when it's installed. The tests run in a second copy of the code and can't see the helper's keys.
- **Somebody who reads a log.** No script says what a setting holds, and Apple hides what's marked as secret.
- **Somebody who takes the app apart.** The helper's keys are in every copy of it. Whoever has them gets [the same limits](runner.md#who-decides) as any phone.

## Setting it up

Once, in this order. Nothing reaches a tester before the last click.

### The repo's owner

1. See that `main` has this page and `ios/SweetWalk.xcodeproj`, and that both checks are green there.
2. Open [Apple's app for GitHub](https://github.com/apps/xcode-cloud) and click Install. Choose "Only select repositories" and this repo, no other. The app may read the code and put a mark on a commit. It can't change the code.

### The Apple account's owner

1. In Xcode 27, open `ios/SweetWalk.xcodeproj` from a clean copy of `main`. Choose Integrate, Create Workflow, then the app and your team.
2. Click Grant Access and sign in to GitHub as yourself. If that's refused, see [below](#if-that-was-refused).
3. Click Start Build to finish. This first build ends red, as it should, because nothing is set yet.
4. Xcode has written your team into the project. Take it out with `git checkout ios/SweetWalk.xcodeproj`. It never belongs in the repo.
5. In App Store Connect, open the app, Xcode Cloud, Manage Workflows and the workflow. Set it like this, and take out whatever isn't here:

| Part | What it has to be |
| --- | --- |
| General | Restrict Editing on, so that only an Admin or App Manager can change any of this |
| Environment | Xcode 27.2 and macOS 27.2 by name, not the latest release. Clean on, so that nothing from the last build gets in |
| Environment Variables | `HELPER_HOME`, `HELPER_KEY`, `HELPER_RUNNER` and `HELPER_RUNNER_KEY`, each marked Secret. `RELEASES` with the word `on`. For friends also `HELPER_FRIENDS`, marked Secret. And `HELPER_MAIL`, if people should be able to write to you. `HELPER_GOOGLE` and `HELPER_FACEBOOK`, if they should be able to [sign in that way](accounts.md#what-each-way-takes). `HELPER_PLUS`, if the app sells its paid plan |
| Start Conditions | Branch Changes, Custom Branches, `main`. No pull requests, no tags, no schedule |
| Actions | One: Archive, iOS, scheme `SweetWalk`. Deployment Preparation has to be "TestFlight (Internal Testing Only)" |
| Post-Actions | None yet |

6. The four values are in your own `ios/Local.xcconfig`, as `SWEETWALK_HOME`, `SWEETWALK_KEY`, `SWEETWALK_RUNNER` and `SWEETWALK_RUNNER_KEY`. This copies one without showing it: `sed -n 's/^SWEETWALK_KEY = //p' ios/Local.xcconfig | tr -d '\n' | pbcopy`
7. `HELPER_FRIENDS` is there as `SWEETWALK_FRIENDS`. With it the app has [friends](friends.md), and asks for five more rights: a friend's link opens it, a friend's phone can ring it, it shares one place in the keychain with the part that opens what they've sent, whoever likes can [sign in with Apple](accounts.md), and finished walks can go into Apple Health. So first go to Certificates, Identifiers & Profiles in your Apple account, or Apple may refuse to sign it. For the app's ID switch on Associated Domains, Push Notifications, Sign in with Apple and HealthKit. The other part is a program of its own inside the app and needs an ID too, `app.sweetwalk.ios.knock`. If it isn't in the list yet, make it with +, App IDs, App, and leave everything in it switched off. For friends' phones to ring, the helper also needs [a key from Apple](friends.md#a-key-from-apple). Without `HELPER_FRIENDS` the app says no word about friends, signing in or Apple Health, and everything else is as it was.
   `HELPER_MAIL` is there as `SWEETWALK_MAIL`: the address behind "Write to us" in the settings and on a friend's page. Everybody who has the app can read it, so take one that's made for this. The server has the same address on [its page about privacy](runner.md#try-it), as `CONTACT`. Without it neither of them is there. Apple wants an app in which people see each other's names to have one.
   `HELPER_PLUS` is there as `SWEETWALK_PLUS`: the product ID of the subscription in App Store Connect. With it the app has a board about the paid plan. Without it nothing is sold, and walks are planned for whoever has signed in and said yes to better picks. Apple takes the first subscription only together with a new version of the app, in the same review.
8. In Users and Access, Xcode Cloud, Infrastructure Validation, switch it off. Otherwise Apple may run a release twice to try out its own computers, and both count against your 25 hours a month.
9. Click Start Build for `main`. When it's green, open it in TestFlight. It has to be marked as internal. Add yourself under Individual Testers, install it, and see that it reaches the helper.
10. Set `RELEASES` to `off`, click Start Build and see it stop. Set it to `on` again.
11. Add the post-action "TestFlight Internal Testing" with the group Team, and never the one for external testing. From here on, every push to `main` reaches the group. The group's own automatic distribution doesn't do that for builds from Xcode Cloud.

### If that was refused

Apple says that whoever connects a repo has to be its admin. On somebody's own account that's only the owner, and we don't know whether it's enough that they've installed the app. If it isn't, there are two ways:

- Move the repo to a GitHub organization in which both of you are owners.
- Keep a private copy of the repo on your own GitHub account, and connect that one. Then a release is one more push, to your copy, and nobody else can make one.

### The repo's owner, once it's public

Rules for a branch are free on a public repo. On a private one they need GitHub Pro.

1. Settings, Rulesets, New ruleset, New branch ruleset. Make it Active, for the default branch. Ask for a pull request with one approval and for the checks `offline` and `later`. Block force pushes and deletions.
2. Settings, Actions, General. Ask for approval for all external contributors and for actions pinned to a full-length commit SHA, and let workflows only read.
3. Settings, Collaborators. Everybody on that list can release. Take out whoever no longer needs it.

## The helper goes first

If a change touches what the app and the helper say to each other (`shared/runner.json`, `shared/friends.json`, `server/`, `edge/`), put the new helper live before that change gets to `main`: `node edge/cloud.mjs`, from the very same code. A newer helper understands older apps. An older helper doesn't understand a newer app, and nobody would notice: it says nothing, and the app goes on without it. That happened on 2026-12-26, on our own phones only.

So before anything is built, [a small script of ours](../ios/ci_scripts/understood.mjs) asks the helper that's live: would you understand this? It goes through everything the app can say, with the examples in `shared/runner.json`, `shared/note.json`, `shared/cards.json` and `shared/sellers.json`. The helper answers yes or no. It looks nothing up, orders nothing and keeps nothing for it. It also has to have our privacy policy at `/privacy`, because every copy of the app leads there. With friends in the app, there also has to be a place for their letters, and a file that says which app opens their links. One no ends the release.

Nothing else that runs before the build hears where the helper is, or its key. The script gets them through its input, and the packages for the tests aren't there yet.

Before real restaurants can be ordered from, and before every release while they can, ask whether Square still answers the way we read it: `npm run check -- square`. On December 29, 2026, it didn't, and nearly every open restaurant counted as closed. The command only reads and makes no cart. When it's red, `node edge/cloud.mjs --shops look` keeps the menus and leaves ordering to the restaurants until it's repaired.

A helper that understands a question can still answer it badly. So after putting it live, take one walk with the new app and look into the helper's log, `node edge/cloud.mjs --log`.

## When it goes red

A red build never reaches a tester. The log is in App Store Connect, under the app and Xcode Cloud. Look for the line that starts with `error:`

| It says | What to do |
| --- | --- |
| `is red, so nothing is released` | Fix the test or the code, and push |
| `The helper doesn't understand everything this app says`, `The helper is older than this app` or `can't take friends' letters yet` | Put the helper live from the same commit, `node edge/cloud.mjs`. Then click Start Build |
| `Nobody answers where the helper should be` | See whether it's up: `node edge/cloud.mjs --log`. If it is, look at `HELPER_RUNNER` in the workflow |
| `isn't what ios/project.yml makes` | Run `npm run project`, and commit what it changes |
| `is missing in the workflow` or `has to be` | Put the right value into the workflow |
| `is too low` | Raise `MARKETING_VERSION` in `ios/SweetWalk.xcconfig`. Or give Apple a higher number to go on from: the app, Xcode Cloud, Settings, Build Number, Edit |
| `Start a new build of main instead` | Click Start Build, not Rebuild |
| `This needs Xcode 27` or `This needs macOS 27` | Choose it in the workflow, under Environment |
| `isn't the file whose hash is in` | Don't change the hash to make it green. First find out why that file is another one |
| `which is only for us` | Something for tests got into the app. Take it out |
| `which sounds unfinished` or `only practice may say anything like that` | Say it without that word. Only practice may talk about money for testing, and each of its sentences is in `ios/ci_scripts/words.json` |
| `asks for something that no release asks for` | iOS would ask people for something new. If that's meant, it belongs in `ios/project.yml` under `info`, in both languages, and into our policy |
| `may do something new` | The app asks for a new right. If that's meant, `ios/ci_scripts/inside.py` has to know it |
| `isn't the app that a friend's link to our own address opens` | Switch on Associated Domains for the app's ID at Apple. If it's on, look whether `HELPER_FRIENDS` was changed while the build ran |
| `can't be rung by a friend's phone` | Switch on Push Notifications for the app's ID at Apple, and click Start Build |
| `doesn't leave the names beside the bells where` | Look in `ios/SweetWalk/Friends.entitlements` and at `SweetWalkKnock` in `ios/project.yml`: both have to name the same place, and the app's own has to come first |
| `isn't marked for internal testers only` | Look in TestFlight. If the build isn't marked there either, somebody changed Deployment Preparation: set it back, and expire that build. If it is, Apple marks it in another way than we knew, and `ios/ci_scripts/inside.py` has to learn that |

## Pause it

Set `RELEASES` to `off` in the workflow, which takes an Admin or App Manager of the Apple team. Every build after that stops before it does anything, and says that it's paused. To go on, set it to `on` and click Start Build. A build that was already running doesn't notice, so cancel that one yourself.

## Take it back

- **A build that shouldn't be out.** In TestFlight, open the build and click Expire Build. Nobody can install it after that. Apple doesn't say what happens on phones that have it, so push something better.
- **The helper's keys.** Pause first. Where you run `node edge/cloud.mjs`, delete `.runtime/key` and `.runtime/runner-key`, and run it again. It makes new ones, and the apps that are out can't reach the helper any more. Put the new ones into `HELPER_KEY` and `HELPER_RUNNER_KEY`, go on, and expire the old builds.
- **Somebody who can push.** The repo's owner takes them off the list under Settings, Collaborators. Then change the helper's keys, because they could have read them.
- **Somebody in the Apple team.** The account's owner takes them out under Users and Access.
- **All of it.** The repo's owner opens [their apps at GitHub](https://github.com/settings/installations), then Xcode Cloud, Configure, Uninstall. The account's owner opens their name in App Store Connect, Edit Profile, Xcode Cloud, Integrations, Unlink.

## To the App Store

Apple marks what Xcode Cloud makes for us as internal, and such a build can never be submitted. So this one is made on the Mac of the Apple account's owner, and three looks hold it to what Apple asks for. What goes into Apple's forms is in [the papers for the App Store](store.md).

1. **Decide the address.** Every copy of the app goes on asking there for as long as somebody has it, so it has to be on a domain of ours. An address that a host only lends us, such as one at `workers.dev`, is refused.
2. In a clean copy of the commit, run `npm ci --ignore-scripts`, `npm test` and `swift test --package-path ios/SweetWalkKit`.
3. Put your own `ios/Local.xcconfig` there, with `SWEETWALK_SHARED = YES`, `SWEETWALK_MAIL`, a `CURRENT_PROJECT_VERSION` that's higher than any this version has at Apple, and one more line, `SWEETWALK_FINAL`, with the address you've decided on. From then on a release build in this copy is held to what Apple asks for, and one that lacks something doesn't get done.
4. Run `node ios/ci_scripts/understood.mjs for-review`. It asks the server that's live whether it understands this app, and [whether it's ready for the App Store](runner.md#try-it): somebody can write to us at `/support`, and it's the address the app has. An account ends at Apple too. Practice is open, because that's how a reviewer sees an order through. Test money is taken at the made-up shop and nowhere else.
5. In Xcode, archive it. In the Organizer click Distribute App, Custom, App Store Connect, and Export. Take care not to choose TestFlight Internal Only.
6. Look at the very file Apple would get:

   ```
   dir=$(mktemp -d) && unzip -q SweetWalk.ipa -d "$dir" && python3 -I ios/ci_scripts/inside.py for-review "$dir/Payload/SweetWalk.app"
   ```

   It says nothing when all is well. It refuses a build that's marked for internal testers, one that leads anywhere but to the final address, one that nobody can write to us from, and one that may do more on a phone than we know of.
7. Send that same file with Apple's app Transporter, and choose the build in App Store Connect.
8. Write its version and number into `ios/ci_scripts/by-hand.txt`, give Xcode Cloud a higher next number, and leave behind what it saves on a phone, as in [step 6 below](#by-hand).

| It says | What to do |
| --- | --- |
| `nobody has said which address is the final one` | Put `SWEETWALK_FINAL` into `ios/Local.xcconfig` |
| `only lends us` | Put the server at a domain of yours first, `node edge/cloud.mjs --at walk.your.domain` |
| `has no address where people can write to us` | Put `SWEETWALK_MAIL` into `ios/Local.xcconfig`, and the same address into the server |
| `is marked for internal testers only` | Export it again, and choose App Store Connect |
| `isn't ready for the App Store` | `node edge/cloud.mjs` says what the server lacks, and how to put it in |

## By hand

For a day when Xcode Cloud is down, and for our own testers only. This takes the Apple account's owner.

1. In a clean copy of `main`, run `npm ci --ignore-scripts`, `npm test` and `swift test --package-path ios/SweetWalkKit`.
2. Put your own `ios/Local.xcconfig` there, with `SWEETWALK_SHARED = YES` in it. Add `CURRENT_PROJECT_VERSION`, one higher than the highest number this version has in TestFlight. Don't use a date, because Xcode Cloud has to count on from there. Then run `node ios/ci_scripts/understood.mjs by-hand`, which asks the helper that's live whether it understands this app.
3. Archive it in Xcode. Then run `python3 -I ios/ci_scripts/inside.py by-hand` with the path of the `SweetWalk.app` in the archive. It says what's wrong, and nothing when nothing is.
4. In the Organizer, click Distribute App and choose TestFlight Internal Only.
5. Write the version and the number into `ios/ci_scripts/by-hand.txt`, and give Xcode Cloud a next number that's one higher.
6. Leave behind what this build saves on a phone, so that the ones after it can show that nobody loses anything. On the commit that went out, with its number instead of 57:

   ```
   KEPT_OUT="$PWD/ios/SweetWalkKit/Tests/Fixtures/stall-57.json" swift test --package-path ios/SweetWalkKit --filter thisVersionWritesDownWhatItSaves
   ```

   Commit the file and never make it again. `npm test` is red until it's there.

## Open the repository to everybody

Whoever opens a repository opens every version of every file in it, who made each change with their address, every branch and every pull request. So look first:

```
npm run public -- --history
```

It goes through every commit of the branch you're on and says which kinds of private things are in there and in how many commits. It never says what they are. With `--remotes=origin` behind it, it goes through every branch that was fetched. What's in pull requests at GitHub it can't see.

**A fresh one has none of that.** This puts the files of the version you're on into a new folder, as one commit that names nobody, and then looks through all of it:

```
npm run public -- ../sweet-walk-open
```

It sends nothing anywhere. When it ends with a ✔, somebody makes an empty public repository at GitHub and pushes that folder there. When it ends with a ✖, it says in which file and line something private is. `test/private.test.mjs` looks for the same things in every file each time the tests run, and [private.mjs](../test/private.mjs) has the list of kinds. A name goes into it as a fingerprint: `node test/private.mjs WORD` says which.
