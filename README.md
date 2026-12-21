# MeshCore Bot Firmware (fork of Colorado Mesh)

[![Firmware Build](https://github.com/skowron0/meshcore-bot-firmware/actions/workflows/firmware-build.yml/badge.svg)](https://github.com/skowron0/meshcore-bot-firmware/actions/workflows/firmware-build.yml)
[![Latest Release](https://img.shields.io/github/v/release/skowron0/meshcore-bot-firmware?include_prereleases&sort=semver)](https://github.com/skowron0/meshcore-bot-firmware/releases)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)

Companion-radio firmware for the Colorado Mesh community, built on top of
[MeshCore](https://github.com/meshcore-dev/MeshCore). It adds an in-firmware
"firmware bot" that responds to chat commands like `ping`, `trace`, `path`,
`status`, `neighbors`, `sig`, and `magic8`, with multi-bot response
coordination so nearby Colorado bots don't all reply at once.

The bot runs entirely on-device: no internet, no companion-app bridge, no
cloud. Useful as a low-friction probe / utility node on the Colorado mesh.

> **Fork `skowron0`** — baza MeshCore **1.19.0**, bot z [Colorado-Mesh/meshcore-bot-firmware](https://github.com/Colorado-Mesh/meshcore-bot-firmware)
> (cmesh-bot-v0.2.3). Jeden firmware dla wszystkich węzłów: kanały i teksty odpowiedzi ustawia się z CLI,
> bez rekompilacji.

## Konfiguracja bota (PL)

Komendy `bot ...` działają z każdego CLI węzła: ekran CLI w aplikacji MeshCore, zdalne zarządzanie
(dla kontaktów z uprawnieniem do CLI) oraz konsola szeregowa. Ustawienia zapisują się od razu
w pamięci flash i przetrwają restart oraz aktualizację firmware.

| Komenda | Co robi |
|---|---|
| `bot` | Podsumowanie: włączony?, strefa czasu, tryby, kanał alarmowy, tekst ponga |
| `bot on` / `bot off` | Włącza/wyłącza bota (przekazywanie emergency działa dalej, jeśli ustawione) |
| `bot reply` | Lista kanałów, na których bot odpowiada |
| `bot reply add <kanał>` / `bot reply remove <kanał>` | Dodaje/usuwa jeden kanał (maks. 10) |
| `bot reply <k1> [k2] ...` | Podmienia całą listę. Nazwy bez spacji, `#` opcjonalny |
| `bot emergency <kanał\|off>` | Kanał alarmowy przekazywany na kanał publiczny, `off` wyłącza |
| `bot public <kanał>` | Kanał publiczny (cel przekazywania emergency) |
| `bot pong <tekst>` | Odpowiedź na `ping`, np. `bot pong Pong z Turku!` |
| `bot about <tekst>` | Odpowiedź na `about` |
| `bot pong reset` / `bot about reset` | Przywraca tekst domyślny |
| `bot greet [on\|off\|reset\|<tekst>]` | Powitanie przy pierwszej wiadomości danej osoby danego dnia na danym kanale (domyślnie włączone: „Cześć {user}, miłego dnia!”) |
| `bot tz auto\|node` | `auto`: czas polski z automatycznym przejściem zima/lato (domyślnie); `node`: z `set tz.offset` |
| `bot args on\|off` | `off` (domyślnie): bez `!` reaguje tylko na samo słowo (`ping`), nie na `ping mnie`; z `!` argumenty działają zawsze (`!roll 20`) |
| `bot tokens on\|off` | `on` dokleja `[1a2b]` na początku odpowiedzi (lepsze tłumienie duplikatów między botami); domyślnie `off` |
| `bot commands [enable\|disable <nazwa>]` | Lista wyłączonych komend / włączanie i wyłączanie |
| `bot known [add <hex12> [etykieta]\|remove <hex12>]` | Lista „znanych botów” do koordynacji odpowiedzi |
| `bot delay <base_ms> <jitter_ms>`, `bot advert <local_ms> <flood_ms>` | Opóźnienia odpowiedzi i interwały advertów |
| `bot stats`, `bot defaults`, `bot help` | Statystyki, reset ustawień bota, pomoc |

W tekstach `{name}` wstawia nazwę węzła, a `{user}` wzmiankę `@[nadawca]`.

**Powitania:** bot pamięta, kto już się dziś odezwał na którym kanale (tylko kanały z listy `bot reply`,
nie DM-y). Pierwsza wiadomość dnia, która nie jest komendą, dostaje powitanie. Doba liczy się według
czasu bota (`bot tz`), a gdy zegar nie jest ustawiony, bot nikogo nie wita. Pamięć jest tylko w RAM, więc po
restarcie ktoś może dostać drugie powitanie tego samego dnia. Pomijane są wiadomości wyglądające na
odpowiedzi botów (`@[...]`, `[abcd]`) i nadawcy z „bot” w nazwie, żeby boty nie witały się nawzajem.
Jeśli kilka botów jest na tym samym kanale, ustaw im ten sam tekst powitania: wtedy koordynator
wyśle tylko jedno.

Domyślnie (bez żadnej konfiguracji) bot odpowiada na `#bot #testing #witkowo #test #gniezno
#niechanowo #gozdowo #konin #turek`, `about` zwraca „Autonomic bot: …”, a czas liczy w polskiej
strefie. Na każdym węźle wystarczy ustawić to, co się różni:

```
bot pong Pong z Witkowa!        (na drugim: bot pong Pong z Turku!)
bot emergency off               (jeśli nie chcesz przekazywania #emergency -> Public)
```

Bot reaguje tylko na kanały, które ma dodane w aplikacji (klucze kanałów nadal dodaje się w aplikacji).
Jeśli dwa boty słyszą to samo `ping` na tym samym kanale, koordynator celowo puszcza tylko
odpowiedź bliższego (mniej hopów), żeby nie spamować kanału.

### Aktualizacja bazy MeshCore

```sh
git submodule update --init
bash scripts/update-meshcore.sh repeater-v1.20.0   # dowolny tag/gałąź/commit z meshcore-dev/MeshCore
# przy konfliktach: popraw pliki w vendor/MeshCore, git -C vendor/MeshCore add ..., potem:
bash scripts/update-meshcore.sh --continue
bash scripts/verify.sh --no-build && git commit -m "Update MeshCore base to ..."
```

Skrypt przenosi kolejkę łatek (`patches/meshcore/`) na nową bazę, eksportuje ją ponownie i przypina
submoduł. Po wypchnięciu CI zbuduje reprezentatywne płytki.


## What's different from upstream MeshCore

The release-built firmware applies a patch queue (`patches/meshcore/`) on top
of a pinned MeshCore commit. The patches add:

- A bot command registry (`help`, `cmd`, `ping`, `test`, `hello`, `about`,
  `roll`, `dice`, `coin`, `status`, `channels`, `version`, `stats`, `magic8`,
  `path`, `trace`, `tracer`, `prefix`, `time`, `lora`, `id`, `neighbors`,
  `sig`, `air`)
- Channel-aware response policy (`#bot`, `#testing` for normal commands;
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

The upstream base is MeshCore **1.17.1**, pinned to `d9296435`; local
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

Provision `#bot`, `#testing`, and `#emergency` with your companion app before
using their commands or forwarding. Firmware creates `Public` on startup;
bot preferences define channel policy names and do not create channel keys
or membership. The default policy names are `#bot`, `#testing`,
`#emergency`, and `Public`. Send commands on
`#bot` (or DM the bot directly) without any prefix, for example:

| Command | Response |
|---|---|
| `ping` | `Pong` |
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

If you're testing alongside other Colorado bots, the response coordinator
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
