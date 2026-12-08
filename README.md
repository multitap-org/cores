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
| mgba-link | `01`-`05-squirbie-*.patch`, `06-multitap-link.patch` and `07-multitap-link-idle-peer.patch` (an experimental core of its own, mGBA Link, pinned to mGBA master; work in progress; 07: a Game Boy peer with its serial port off gives 0x00, only a missing one 0xFF) | The GBA and Game Boy link cable over the frontend's link bus: the experimental link interface (`RETRO_ENVIRONMENT_GET_LINK_INTERFACE`, env 109) of RetroArch pull request #20167, still a draft upstream. `01`-`05` are five GBA serial fixes from Squirbie/handheld-link-cores (`cores/gba-mgba-dual/patches` 0001, 0002, 0010, 0011 and the core part of 0016; MPL-2.0, credited in each patch): savestate-exact lockstep, cycle counters that survive the int32 wrap, a normal-mode start that honours the clock selection and waits for a clock on the external one, VRAM contention and SIO events kept in savestates, and a multiplayer parent that stops its transfer when it writes the start bit back to 0. 0002 is ported (upstream had already changed one of its lines). `06` adds `src/platform/libretro/link_port.{c,h}` (the port's clock, advances, messages applied at their landing tick), `link_gba.{c,h}` (protocol `gba-sio`: multiplayer for up to 4 consoles, normal 8/32-bit; the payloads of RetroXR/mgba's `sio_netlink.c`, which defined the id), `link_gb.{c,h}` (`gb-sio`, the same exchange as SameBoy Link's) and `libretro_link.h` (that pull request's part of libretro.h, MIT). Both ends of a transfer follow the clocking console's verdict (which peers it counted as ready, and what it took from them), never their own timing, and count the transfers; a count out of step is logged as "Link cable: desync at transfer N". While a port is attached each `retro_run` covers one video frame of emulated time and shows the last frame finished; a frontend that doesn't answer env 109 gets mGBA unchanged. Not yet: the link state in savestates, single-cartridge play, the GameCube (`gba-joy`) and infrared ports. Test content: hand-assembled ROMs where two consoles exchange words, run with host-libretro's `libretro_link_pair`. |

Every other core is built from upstream as it is.

Locally (Linux):

```sh
git clone --recursive https://github.com/multitap-org/cores.git
scripts/build-core.sh sameboy linux && scripts/smoke.sh sameboy linux
ANDROID_NDK_ROOT=~/Android/ndk/android-ndk-r30 scripts/build-core.sh sameboy android
```

The scripts are MIT (LICENSE); every core keeps its own license.
