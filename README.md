# MeshCore Bot Firmware (fork of Colorado Mesh)

[![Firmware Build](https://github.com/skowron0/meshcore-bot-firmware/actions/workflows/firmware-build.yml/badge.svg)](https://github.com/skowron0/meshcore-bot-firmware/actions/workflows/firmware-build.yml)
[![Latest Release](https://img.shields.io/github/v/release/skowron0/meshcore-bot-firmware?include_prereleases&sort=semver)](https://github.com/skowron0/meshcore-bot-firmware/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

Companion-radio firmware built on top of
[MeshCore](https://github.com/meshcore-dev/MeshCore) **1.19.0**. It is a fork of
[Colorado-Mesh/meshcore-bot-firmware](https://github.com/Colorado-Mesh/meshcore-bot-firmware)
(cmesh-bot-v0.2.3) and adds an in-firmware "firmware bot" that responds to chat commands like
`ping`, `trace`, `path`, `status`, `neighbors`, `sig`, and `magic8`, with multi-bot response
coordination so nearby bots don't all reply at once.

The bot runs entirely on-device: no internet, no companion-app bridge, no cloud. One firmware
image serves every node: reply channels and response texts are set at runtime from the CLI, so
nothing needs to be recompiled per node.

## Configuring the bot

`bot ...` commands work from any node CLI: the CLI screen in the MeshCore app, remote admin
(for contacts allowed to use the CLI), and the serial console. Settings are saved to flash
immediately and survive reboots and firmware updates.

| Command | What it does |
|---|---|
| `bot` | Summary: enabled, time zone mode, flags, emergency channel, ping reply |
| `bot on` / `bot off` | Enable/disable the bot (emergency forwarding keeps working if configured) |
| `bot reply` | List the channels the bot answers on |
| `bot reply add <ch>` / `bot reply remove <ch>` | Add/remove one channel (10 max) |
| `bot reply <ch1> [ch2] ...` | Replace the whole list. Names without spaces, leading `#` optional |
| `bot emergency <ch\|off>` | Emergency channel forwarded to the public channel; `off` disables forwarding |
| `bot public <ch>` | Public channel (target of emergency forwards) |
| `bot pong <text>` | Reply to `ping`, e.g. `bot pong Pong from Turek!` |
| `bot about <text>` | Reply to `about` |
| `bot pong reset` / `bot about reset` | Restore the default text |
| `bot greet [on\|off\|reset\|<text>]` | Greeting for a sender's first message of the day on a channel (on by default) |
| `bot tz auto\|node` | `auto`: Central European time with automatic DST (default); `node`: the node's `set tz.offset` |
| `bot args on\|off` | `off` (default): without `!` only a bare command word triggers the bot (`ping`, not `ping me`); with `!` arguments always work (`!roll 20`) |
| `bot tokens on\|off` | `on` prefixes replies with `[1a2b]` request tokens (better duplicate suppression between bots); `off` by default |
| `bot commands [enable\|disable <name>]` | List disabled commands / enable or disable one |
| `bot known [add <hex12> [label]\|remove <hex12>]` | "Known bots" list used for response coordination |
| `bot delay <base_ms> <jitter_ms>`, `bot advert <local_ms> <flood_ms>` | Response delays and advert intervals |
| `bot stats`, `bot defaults`, `bot help` | Counters, reset bot settings, help |

In reply texts `{name}` is replaced with the node name and `{user}` with an `@[sender]` mention.

Out of the box the bot answers on `#bot #testing #witkowo #test #gniezno #niechanowo #gozdowo
#konin #turek`, `about` returns "Autonomic bot: ...", and times use Central European time. On each
node, set only what differs, for example:

```
bot pong Pong z Witkowa!        (on the other node: bot pong Pong z Turku!)
bot emergency off               (if you don't want #emergency forwarded to Public)
```

The bot only sees channels that are added to the node in the app (channel keys are still managed
in the app). If two bots hear the same `ping` on the same channel, the coordinator deliberately lets
only the closer one (fewer hops) answer, to keep the channel quiet.

### Daily greeting

The bot remembers who has already spoken on which channel today (reply channels only, not DMs).
A sender's first message of the day that is not a command gets the `bot greet` text, by default
"Cześć {user}, miłego dnia!". Days follow the bot's local time (`bot tz`); while the clock is not
set, nobody is greeted. The memory is RAM-only, so after a reboot someone may be greeted a second
time that day. Messages that look like bot replies (`@[...]`, `[abcd]`, `# `) and senders with
"bot" in their name are skipped, so bots don't greet each other. If several bots share a channel,
give them the same greeting text so the coordinator sends only one. The greeting is compiled out
on Wio E5 boards (`BOT_GREETING=0`), which have no flash to spare.

### Updating the MeshCore base

```sh
git submodule update --init
bash scripts/update-meshcore.sh repeater-v1.20.0   # any tag, branch or commit of meshcore-dev/MeshCore
# on conflicts: fix the files in vendor/MeshCore, git -C vendor/MeshCore add ..., then:
bash scripts/update-meshcore.sh --continue
bash scripts/verify.sh --no-build && git commit -m "Update MeshCore base to ..."
```

The script rebases the patch queue (`patches/meshcore/`) onto the new base, re-exports it and
pins the submodule. After pushing, CI builds the representative boards.

## What's different from upstream MeshCore

The release-built firmware applies a patch queue (`patches/meshcore/`) on top
of a pinned MeshCore commit. The patches add:

- A bot command registry (`help`, `cmd`, `ping`, `test`, `hello`, `about`,
  `roll`, `dice`, `coin`, `status`, `channels`, `version`, `stats`, `magic8`,
  `path`, `trace`, `tracer`, `prefix`, `time`, `lora`, `id`, `neighbors`,
  `sig`, `air`)
- Channel-aware response policy (configurable reply channels for normal commands;
  `#emergency` for emergency forwards to `Public`; all other channels ignored)
- Multi-bot response coordinator with hop-aware delay, bounded TTL, and
  fingerprint-based suppression so duplicates are avoided across the mesh
- Direct-message (DM) prefixless command parsing
- Two-byte path hash default for compact traces
- Private-key import/export disabled in release builds
- Host-side bot prefs (CLI tunable channels, delay, advert intervals,
  known-bot list)

See `patches/meshcore/` for the full set; each patch is a standalone commit
re-exported from the submodule.

The upstream base is MeshCore **1.19.0**, pinned to `a2921870`; local
changes are reproduced from the ordered patch queue.

## Supported boards

The release workflow builds **every** `*_companion_radio_usb` and
`*_companion_radio_ble` PlatformIO environment exposed by upstream MeshCore,
minus a short exclusion list of BLE variants that don't fit flash (see
`scripts/list-release-companion-envs.sh`). That is 153 USB/BLE firmware environments at the current
pin, across ESP32, NRF52, RP2040, and STM32 platforms (Heltec V3, RAK 4631,
LilyGo T-Echo, T-Beam, T-Deck, Xiao S3, Nano G2, ThinkNode, Meshtiny, Pico W,
and many more). See the
[latest release assets](https://github.com/skowron0/meshcore-bot-firmware/releases/latest)
for the full list.

PR CI builds a smaller "representative" matrix (Heltec V3 USB+BLE, RAK 4631
USB+BLE, RAK 11310 USB, RAK 3x72 USB, Station G3 BLE, and Wio E5 Mini USB)
on every push, covering all four processor platforms and constrained flash budgets.

## Install

Three ways to flash:

### MeshCore web flasher (easiest)

1. Open [flasher.meshcore.io](https://flasher.meshcore.io) in Chrome/Edge.
2. Pick "Custom firmware" and drag in the `*-merged.bin` (ESP32) or `*.uf2`
   (NRF52) file from the
   [latest release](https://github.com/skowron0/meshcore-bot-firmware/releases/latest)
   for your board.
3. Plug the board in, click "Connect", and flash.

### PlatformIO (from source)

```sh
git clone --recurse-submodules https://github.com/skowron0/meshcore-bot-firmware.git
cd meshcore-bot-firmware
python3 -m venv .venv && .venv/bin/python -m pip install --upgrade platformio
bash scripts/apply-patches.sh
cd vendor/MeshCore
pio run -e Heltec_v3_companion_radio_usb -t upload --upload-port /dev/cu.usbserial-0001
```

Swap the env name for your board (see
`grep -rE '^\[env:' vendor/MeshCore/variants/`).

### esptool / nrfutil (manual)

ESP32 boards: `esptool.py write_flash 0x0 <board>-merged.bin`
NRF52 boards: drag the `.uf2` onto the bootloader mass-storage volume, or
use `adafruit-nrfutil dfu serial -pkg <board>.zip -p <port>`.

## Using the bot

Add the reply channels (see `bot reply`) and `#emergency` to the node with your companion
app before using their commands or forwarding. Firmware creates `Public` on startup; bot
preferences only name the channels and do not create channel keys or membership. Send
commands on a reply channel (or DM the bot directly) without any prefix, for example:

| Command | Response |
|---|---|
| `ping` | `Pong!` (or the `bot pong` text) |
| `hello` | `Hello @[<your-name>], from <bot-name>` |
| `path` | Compact route summary back to you, e.g. `Path 3 hops, 2-byte hashes, SNR -6.25 \| 2751 -> ea4d -> 430d` |
| `trace` | Active trace request along your reverse path |
| `sig` | How the bot heard you: request SNR, plus local RSSI and noise floor |
| `status` | Bot uptime, battery, storage, send counters |
| `neighbors` | Nodes heard directly within the last hour |
| `air` | TX/RX airtime and flood/direct packet counters |
| `version` | Firmware version + build date |
| `magic8 <question>` | Classic 8-ball answer |
| `roll`, `dice`, `coin` | Random numbers, D&D dice, coin flips |
| `help` | List chat commands (`cmd diag` lists the diagnostic set) |

In any other channel the bot stays silent (except `#emergency`, which it
re-forwards to `Public`). Emergency forwarding stays active when ordinary
bot commands and adverts are disabled.

If you're testing alongside other bots, the response coordinator
adds a hop-aware delay with quadratic growth (hop bias capped at 50 s,
plus base delay and jitter) so the closest bot wins the race and others
suppress. Response tokens are scoped to their source channel. This avoids spam on the channel.

## Layout

- `vendor/MeshCore/`: pinned upstream MeshCore submodule.
- `patches/meshcore/`: ordered patch queue applied to the submodule.
- `colorado/`: Colorado Mesh overlay files, fixtures, and notes.
- `scripts/`: wrapper scripts for patch, build, verify, and size-report
  workflows.
- `tests/firmware_bot/`: host-side C++ unit tests for the bot code
  (compile and run on your machine, no hardware required).
- `.github/workflows/`: PR CI (`firmware-build.yml`) and tag-driven release
  (`release.yml`).

## Local development

Initialize the submodule and apply patches:

```sh
git submodule update --init --recursive
bash scripts/apply-patches.sh
```

Make firmware changes inside `vendor/MeshCore`, commit them in the submodule
worktree, then export the patch queue:

```sh
bash scripts/export-patches.sh $(git ls-tree HEAD vendor/MeshCore | awk '{print $3}')
```

Build the eight representative companion environments and write size reports:

```sh
bash scripts/build-representative.sh --baseline
```

Run host tests + safety checks:

```sh
python3 tests/firmware_bot/run_tests.py
bash scripts/check-bot-safety.sh
# Or all in one go:
MESHCORE_SKIP_APPLY_PATCHES=1 bash scripts/verify.sh --no-build
```

## Releases

Releases are cut by pushing a `cmesh-bot-vX.Y.Z` tag. See
[RELEASE.md](RELEASE.md) for the full procedure.

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). The short version: edit inside
`vendor/MeshCore`, re-export the patch queue, run `verify.sh`, open a PR.
Patches stay in `patches/meshcore/` so reviewers can see exactly what
deviates from upstream.

## License

MIT, including upstream MeshCore. See [LICENSE](LICENSE) and
[vendor/MeshCore/license.txt](vendor/MeshCore/license.txt).
