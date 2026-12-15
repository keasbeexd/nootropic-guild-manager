# Contributing to the NGM Addon

Bug reports, ideas and pull requests are welcome.

## Reporting and asking

- Bugs and ideas: [open an issue](https://github.com/keasbeexd/nootropic-guild-manager/issues/new/choose). For a problem in game, type `/ngm bug`, press Ctrl+C in the window it opens and paste it into the form.
- Questions and help: the [Discord](https://discord.gg/BCnPbyBSyb).
- Security problems: follow the [security policy](SECURITY.md) and report them privately, not in a public issue.

## Working on the code

[docs/ARCHITECTURE.md](docs/ARCHITECTURE.md) says how the addon is laid out, how sync works and how to test it. The addon is plain Lua and Blizzard frames, no libraries.

- `tests/run.sh` runs the offline tests (needs LuaJIT or Lua 5.1). CI runs them on every release tag.
- The tests can't check frames, layout or Blizzard's restrictions: try those in game, on WoW: Forever.
- Check names and constants against Blizzard's own UI code ([Gethe/wow-ui-source](https://github.com/Gethe/wow-ui-source), branch `forever`) rather than guessing.

## Pull requests

- Open the pull request against `master`, one change per pull request, and say what it does and how you tried it.
- For larger changes, open an issue first so we can agree on the approach.
- Keep it generic: the addon is free for any guild, so nothing in it should be specific to one guild.
- Everything the player sees must read on any tabard color.
- Update the docs in the same pull request: the [README](README.md), the relevant file in `docs/`, and the [CHANGELOG](CHANGELOG.md) for anything players can see.
- The code is under the [PolyForm Shield License 1.0.0](LICENSE). By contributing you agree your change is under the same license.

## Behavior

Be kind and assume good faith. See the [code of conduct](CODE_OF_CONDUCT.md).
