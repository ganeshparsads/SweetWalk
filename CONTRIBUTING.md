# Contributing

[Development](docs/development.md) says how to run Sweet Walk and what each folder is for.

1. Make a branch from `main`.
2. Keep the change small, and add a test if somebody could be hurt, misled or stuck without it.
3. Run `npm ci --ignore-scripts` and `npm test`. If you changed Swift code, also run `swift test` in `ios/SweetWalkKit`.
4. If you added an app file or changed `ios/project.yml`, run `npm run project` and commit what it changes.
5. Open a pull request that says what changed and how you checked it.

Never commit keys, personal data or a real shop's menu. `npm test` looks for them.

Names that begin with `detour`, such as `detour.order.place`, come from the app's first name. Phones, the server and Swytchcode's rules all have to agree on them, so please don't rename them.

Found a security problem? See [Security](SECURITY.md).
