# cores

The libretro cores Multitap's frontends (piccolo) distribute: which cores,
which version, built how, under what license. Not the cores' source: that
stays upstream; our changes are patches here (`cores/<core>/*.patch`, applied
before building and part of the source archive).

- `cores/<core>/core.cfg`: upstream repository, tag + pinned commit, license,
  `free` (true = free-licensed, can ship in store builds; false = non-commercial
  or similar, offered only by the downloader of non-store builds), `type`
  (`main`: listed by default; `legacy`: older versions of a core, and
  `experimental`: unsupported or not fully working in piccolo, both hidden
  until the user ticks OLDER VERSIONS / EXPERIMENTAL in TOOLS > CORES), build
  tools, smoke-test content.
- `cores/<core>/*.patch`: our changes to the core (Multitap's API additions,
  `libretro_extensions.h` from host-libretro), applied in name order.
- `cores/<core>/build.sh`: how the core is built (the toolchain comes from
  `scripts/toolchain.sh`).
- `scripts/build-core.sh <core> <linux|windows|android|web>`: fetches the source at
  the pinned commit, builds, writes `dist/<platform>/<core>_libretro.<ext>`,
  its `.sha256`, the core's license (`<file>-LICENSE`; core.cfg `license_file`,
  default `LICENSE`), and the exact source to `dist/source/`. `web`: a static
  archive (`.a`, Emscripten with `-pthread`) that piccolo's browser build links
  into its wasm (piccolo runs this from its `deps/cores`); not part of releases.
- `scripts/smoke.sh <core> <platform>`: loads the core with host-libretro's
  `libretro_core_info` (the host piccolo uses; built from `deps/`) and runs 300
  frames of our own test content (`smoke/`); on Android it checks arm64 and
  16 KB page alignment.
- `scripts/make-release.sh`: turns the CI's builds into a GitHub Release
  (deterministic zips, the sources, `manifest.cfg` with sizes and SHA-256).
- `tools/index_sign.cpp`: keygen / sign / verify for the downloader's indexes
  (Monocypher EdDSA, the same Monocypher piccolo verifies with). The server's
  publisher (private repo) pulls the latest release, checks it, writes one
  signed index per target to cores.get-piccolo.app.
- `keys/current.public`: the public key the indexes at
  https://cores.get-piccolo.app are signed with (key_id 20ad1a6e8a2bfdca).
  Check one: `index_sign verify keys/current.public linux-x86_64.cfg` (with its
  `.sig` next to it). piccolo will carry it (plus a "next" key for rotation).
- CI (`.github/workflows/build.yml`): piccolo's toolchains. Linux in the
  freedesktop 25.08 Flatpak SDK (x86_64, aarch64), Windows with MSYS2 UCRT64,
  Android with the NDK (API 28, 16 KB pages), the web with emsdk (the version
  piccolo's web build pins).

## Our changes to the cores

Each core is built from its upstream repository at the commit pinned in
`core.cfg`. Small changes are patches in `cores/<core>/*.patch`. When a core
needs bigger changes, it moves to a fork under multitap-org, and `core.cfg`
points to the fork. Every patch, and every fork, is listed and explained
here. A new or changed patch updates this section in the same commit.

| Core | Patch / fork | What it changes, and why |
|------|--------------|--------------------------|
| bsnes | `multitap-run-ahead.patch` | bsnes's own run-ahead ("Internal Run-Ahead") is driven by the frontend instead of a core option, so piccolo's one RUN-AHEAD setting covers bsnes too. The patch adds `libretro_extensions.h` (Multitap's private environment calls, from host-libretro). In `retro_init`, bsnes announces it can do up to 4 frames (`RETRO_ENVIRONMENT_EXT_SET_RUN_AHEAD`). In each `retro_run`, it asks how many frames to run ahead (`RETRO_ENVIRONMENT_EXT_GET_RUN_AHEAD`). The core option is removed. In a frontend that doesn't know the calls (RetroArch, ...), they return false, and with the option gone this bsnes build runs there without run-ahead. bsnes's own rules are unchanged: no run-ahead while fast-forwarding. |
| gambatte-link | `01`-`30-pr292-*.patch`, `31-multitap-link-verdict.patch` and `32-multitap-link-idle-peer.patch` (an experimental core of its own, Gambatte Link, at the same pin as Gambatte; work in progress; 32: a peer with its serial port off gives 0x00, only a missing one 0xFF) | The Game Boy link cable and the Game Boy Color's infrared port over the frontend's link bus: the experimental link interface (`RETRO_ENVIRONMENT_GET_LINK_INTERFACE`, env 109) of RetroArch pull request #20167, still a draft upstream. `01`-`30` are libretro/gambatte-libretro pull request #292 by Davey-Hughes (with Ryan McClelland's serial and infrared commits), one patch per commit, rebased onto our pin unchanged: the cable as protocol `gb-sio` (which that pull request defines), the infrared port, the calendar-time interface for the RTC, and save-state fixes that make two machines save the same bytes (needed for linked states and rollback). Both ports attach when the core option Game Link Mode is Link Cable (infrared on a Game Boy Color, protocol `gbc-ir`); Not Connected stays the default. `31` is ours: the clocking console decides once whether each transfer took place (the peer counted as armed, the byte taken) and sends that verdict with a transfer count in the clock message's spare bytes; the peer follows it instead of deciding from its own timing, and a count out of step is logged as "Link cable: desync at transfer N". The byte layout is mGBA Link's; SameBoy Link sends no verdict yet, and its clocks are taken by the old rule (armed within a transfer's length), so all three share a cable. A frontend that doesn't answer env 109 gets Gambatte unchanged. Test content: `smoke/gb_link.asm`, run with host-libretro's `libretro_link_pair`. |

Every other core is built from upstream as it is.

Locally (Linux):

```sh
git clone --recursive https://github.com/multitap-org/cores.git
scripts/build-core.sh sameboy linux && scripts/smoke.sh sameboy linux
ANDROID_NDK_ROOT=~/Android/ndk/android-ndk-r30 scripts/build-core.sh sameboy android
```

The scripts are MIT (LICENSE); every core keeps its own license.
