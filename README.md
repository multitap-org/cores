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
  tools, smoke-test content, `android_abis` (optional: the Android ABIs the
  core builds for when it can't build for all three, space-separated),
  `web` (the core has a web build: piccolo's Play
  builds every such core from this repository's main, no change to piccolo
  needed; the value is the touch gamepad its page shows, `gb` or `snes`),
  `web_consoles` (optional: how many of the link cable's consoles the core's
  page can run at once, 1 to 4; the page has the core linked in once per
  console, so each one makes the download bigger),
  `web_heavy` (optional: `true` puts the core in Play's HEAVY category, for
  cores too heavy for most browsers; `free=false` still wins) and
  `web_text` (optional: a key of Play's strings for the core's line on the
  start page instead of its systems).
- `cores/<core>/*.patch`: our changes to the core (Multitap's API additions,
  `libretro_extensions.h` from host-libretro), applied in name order.
- `cores/<core>/deps.cfg` (only some cores): the libraries a core's own build
  would download (melonDS DS's CMake fetches eleven), one per line with its
  repository and pinned commit. `build-core.sh` fetches them into
  `multitap-deps/` inside the source before the patches, so the source archive
  holds everything built and the build never goes to the network.
- `cores/<core>/build.sh`: how the core is built (the toolchain comes from
  `scripts/toolchain.sh`).
- `scripts/build-core.sh <core> <platform>`: platform `linux`, `windows`,
  `android-arm64-v8a`, `android-armeabi-v7a`, `android-x86_64` (`android`
  alone: arm64-v8a) or `web`. Fetches the source at the pinned commit, builds,
  writes `dist/<platform>/<core>_libretro.<ext>` (`dist/android-<abi>/` for
  Android),
  its `.sha256`, the core's license (`<file>-LICENSE`; core.cfg `license_file`,
  default `LICENSE`), and the exact source to `dist/source/`. `web`: a static
  archive (`.a`, Emscripten with `-pthread`) that piccolo's browser build links
  into its wasm (piccolo runs this from its `deps/cores`); not part of releases.
- `scripts/smoke.sh <core> <platform>`: loads the core with host-libretro's
  `libretro_core_info` (the host piccolo uses; built from `deps/`) and runs 300
  frames of our own test content (`smoke/`); on Android it checks the ABI and
  16 KB page alignment.
- `scripts/make-release.sh`: turns the CI's builds into a GitHub Release
  (deterministic zips, the sources, `manifest.cfg` with sizes and SHA-256),
  keeping the latest release's files for the cores the run didn't build.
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
  Android with the NDK (API 28, 16 KB pages; arm64-v8a, armeabi-v7a and
  x86_64, the ABIs piccolo's APK carries), the web with emsdk (the version
  piccolo's web build pins).
- Only the cores that changed are built (`scripts/changed-cores.sh`): a
  change under `cores/<core>/` builds that core on every platform; a change
  to what every build shares (`scripts/`, `deps/`, `smoke/`, the workflow), a
  removed core or a run started by hand builds them all; the README, the
  keys and the pin check build nothing. On main the release takes the cores
  this run didn't build from the latest release, unchanged, so each release
  still lists every core.

## Pins

Each core is pinned to one upstream commit, and the pin moves on a schedule,
not with every upstream push (Andrés, 2026-12-08). Fewer versions in the wild
means netplay peers are more likely to be on the same build.

- At most one bump a week per core. Pin the newest release tag if upstream
  made one; otherwise the newest default-branch commit whose upstream CI
  passed.
- Off-cycle bumps only for a reason worth naming (a fix we need, a crash, a
  security issue); the commit message says which.
- No bump when nothing relevant changed.
- `commit=` is always the full hash. One commit per core per bump, so each
  one is easy to revert.
- `tag=` takes one of the forms already in use: the release tag (`0.10.5`,
  `v1.0.5`), `version-hash` (`115-b51612a`), or the bare short hash when
  upstream has no versions (`a50d5ac`).

The weekly check (`.github/workflows/pin-check.yml`, Mondays, or by hand)
runs `scripts/pin-check.sh`. For each core on GitHub it finds what the rule
would pin and, when that is newer, opens or updates one PR on `pin/<core>`
that changes only `tag=` and `commit=`. The PR has the compare link, the
commits, upstream's CI result and a warning when the core carries patches.
A core pinned to a release tag only moves to a newer release. Upstream CI
counts as passed when a check succeeded and none failed or is pending
(libretro's Crowdin job, `create_intl_file`, is ignored). A head that failed
is passed over for the newest commit that passed, up to 10 back; a head with
no CI at all is taken as it is, and the PR says so. Cores elsewhere (dosbox-pure, on
Codeberg) are listed in the job summary and bumped by hand. The PRs are
merged by hand, never automatically. To see what it would propose today:

```sh
scripts/pin-check.sh --dry-run [<core>...]
```

## Our changes to the cores

Each core is built from its upstream repository at the commit pinned in
`core.cfg`. Small changes are patches in `cores/<core>/*.patch`. When a core
needs bigger changes, it moves to a fork under multitap-org, and `core.cfg`
points to the fork. Every patch, and every fork, is listed and explained
here. A new or changed patch updates this section in the same commit.

The link cores' `*-multitap-link-name.patch` give each its own name in
`retro_get_system_info` (Beetle NeoPop Link, Gambatte Link, mGBA Link,
SameBoy Link), so a frontend's core list tells them from the cores they come from.

| Core | Patch / fork | What it changes, and why |
|------|--------------|--------------------------|
| beetle-ngp-link | `01-multitap-link-interface.patch`, `02-retroxr-ngp-sio-link-cable.patch`, `03-multitap-link-interface-109.patch`, `04-multitap-link-name.patch` and `05-multitap-link-frame-rules.patch` (an experimental core of its own, Beetle NeoPop Link, at the same pin as Beetle NeoPop; work in progress; 05: env 109's frame rules) | The Neo Geo Pocket's link cable over the frontend's link bus. `02` is RetroXR's ngp-sio driver (RetroXR/beetle-ngp-libretro, branch `libretro-link`, Ryan McClelland), unchanged: `mednafen/ngp/link.c` puts SIO0 on the bus as protocol `ngp-sio`, timed in TLCS-900H ticks (6.144 MHz), meeting every four scanlines, bytes paced at 19200 baud; the interrupts INTRX0 / INTTX0 put right, the receive buffer and the /RTS - /CTS handshake the BIOS calls use, and the serial and link state in savestates. RetroXR verified it with Gals' Fighters, Fatal Fury F-Contact, Bust-A-Move Pocket, KOF R-1 and R-2, SNK vs. Capcom: Match of the Millennium, The Last Blade, Magical Drop Pocket and Sonic Pocket Adventure. RetroXR wrote it for an older draft of the interface (env 94); `01` adds RetroArch pull request #20167's `libretro_link.h` (MIT) and `03` moves the driver onto it (env 109, `interface_version`, a port list of one port for two consoles, `send_msg` / `recv_msg`). `05` follows env 109's frame rules, which `03` left in env 94's model: while the port is attached each `retro_run` covers one frame of emulated time (515 x 199 ticks), not one to vblank, with the frame-start advance and the frame-end publish; RTS goes out only inside `retro_run` (a reset says it at the next frame start). Not yet played linked. A frontend that doesn't answer env 109 gets Beetle NeoPop unchanged. |
| bsnes | `multitap-run-ahead.patch` | bsnes's own run-ahead ("Internal Run-Ahead") is driven by the frontend instead of a core option, so piccolo's one RUN-AHEAD setting covers bsnes too. The patch adds `libretro_extensions.h` (Multitap's private environment calls, from host-libretro). In `retro_init`, bsnes announces it can do up to 4 frames (`RETRO_ENVIRONMENT_EXT_SET_RUN_AHEAD`). In each `retro_run`, it asks how many frames to run ahead (`RETRO_ENVIRONMENT_EXT_GET_RUN_AHEAD`). The core option is removed. In a frontend that doesn't know the calls (RetroArch, ...), they return false, and with the option gone this bsnes build runs there without run-ahead. bsnes's own rules are unchanged: no run-ahead while fast-forwarding. |
| gambatte, gambatte-link | `01-multitap-game-boy-pad.patch` (gambatte), `37-multitap-game-boy-pad.patch` (gambatte-link) | Every core that plays the Game Boy offers the same controller, "Nintendo Game Boy" (`RETRO_DEVICE_SUBCLASS(RETRO_DEVICE_JOYPAD, 0)`, as SameBoy, which needs no patch), with the same buttons and nothing else on it, so a frontend shows one name and one mapping whichever core runs. Gambatte declared none, and read turbo (X, Y), the palette (L, R) and fast forward (R2) besides the Game Boy's buttons: those go, with the turbo period option; the palette stays a core option. Multitap-only, not for upstream. |
| gearboy | `01-multitap-game-boy-pad.patch` | The same controller: "Nintendo Game Boy" comes first and "Joypad Auto", the same pad under another name, goes. |
| gambatte-link | `01`-`30-pr292-*.patch`, `31-multitap-link-verdict.patch`, `32-multitap-link-idle-peer.patch`, `33-multitap-no-link-options.patch`, `34-multitap-link-inbox.patch`, `35-multitap-link-name.patch` and `36-multitap-link-wanted.patch` (an experimental core of its own, Gambatte Link, at the same pin as Gambatte; work in progress; 32: a peer with its serial port off gives 0x00, only a missing one 0xFF; 33: no Game Link options, the cable always attached and the network modes not offered; 34: an inbox for the longest horizon, so a fast-clocking peer at the start no longer overflows it; 36: the game clocks a transfer with nobody on the cable and the core says so through Multitap's `RETRO_ENVIRONMENT_EXT_LINK_WANTED` (host-libretro's `libretro_extensions.h`), so the frontend can offer more consoles) | The Game Boy link cable and the Game Boy Color's infrared port over the frontend's link bus: the experimental link interface (`RETRO_ENVIRONMENT_GET_LINK_INTERFACE`, env 109) of RetroArch pull request #20167, still a draft upstream. `01`-`30` are libretro/gambatte-libretro pull request #292 by Davey-Hughes (with Ryan McClelland's serial and infrared commits), one patch per commit, rebased onto our pin unchanged: the cable as protocol `gb-sio` (which that pull request defines), the infrared port, the calendar-time interface for the RTC, and save-state fixes that make two machines save the same bytes (needed for linked states and rollback). Both ports are always attached (infrared on a Game Boy Color, protocol `gbc-ir`): patch 33 leaves out the Game Link options; with no link interface the ports stay empty. `31` is ours: the clocking console decides once whether each transfer took place (the peer counted as armed, the byte taken) and sends that verdict with a transfer count in the clock message's spare bytes; the peer follows it instead of deciding from its own timing, and a count out of step is logged as "Link cable: desync at transfer N". The byte layout is mGBA Link's, and SameBoy Link sends the same verdict (its `02`), so all three share a cable. A frontend that doesn't answer env 109 gets Gambatte unchanged. Test content: `smoke/gb_link.asm`, run with host-libretro's `libretro_link_pair`. |
| lotusgba | `01-multitap-link-speed.patch` | With a remote link on, LotusGBA ran every clock once per instruction, even with nothing on the cable: a frame of Pokémon Emerald took 14.5 ms on an Orange Pi 5 Plus instead of 6.3, so it couldn't keep full speed there. The patch keeps its event scheduler and its halt fast-forward on with a remote link: the deferred cycles run right before the link reads or changes anything (a poll, a transfer that starts, a word that arrives), and an event still gets its own instruction's cycles alone. Now 6.7 ms, with the same picture and clock on every one of 1500 frames, as cable parent, cable child and wireless; the core's own tests pass. Nothing changes without a link. |
| melondsds | `01-multitap-video-views.patch` and `02-multitap-no-stick-cursor.patch` | piccolo lays out the DS screens itself (SCREEN LAYOUT, SCREEN MANAGER) with libretro's experimental `RETRO_ENVIRONMENT_SET_VIDEO_VIEWS`. Each `retro_run` the core asks `RETRO_ENVIRONMENT_GET_VIDEO_VIEWS_STATUS`; while the frontend answers `RETRO_VIDEO_VIEWS_STATUS_PRESENTS`, the frame is always Top/Bottom with no gap, the secondary screen at 100% and no rotation, and the map goes out before each frame: the top screen as screen 0 and the bottom one as screen 1, each 256 x 192 times the resolution scale, 4:3. The "next screen layout" hotkey does nothing then and the input descriptors go out again without it (R3); every screen layout option is hidden (the layouts, their number, the gap, the hybrid options, the secondary screen's scale), and so is "Show Screen Layout", whose "Layout n/m" leaves the on-screen status. When PRESENTS goes away, an empty map clears the views once and the player's layouts, options and descriptors come back. The on-screen status also stops going out empty: it counted its own terminator, so an empty line went out every frame. Touch is unchanged: the frontend gives the pointer in packed-frame terms. The bundled `libretro.h` doesn't have the calls yet, so the patch adds `src/libretro/video_views.hpp` with libretro-common's layout. In a frontend that doesn't answer (RetroArch today), melonDS DS is unchanged. `02` takes out the core's own cursor on the right stick (R2 touched, L2 sped it up): touch comes from the frontend's pointer alone, which piccolo moves with the right stick. Touch Mode and the joystick cursor's four options go; the descriptors name the pointer (Touch Screen X / Y, Touch) instead of R2 and the right stick, so the remapper keeps a row for the touch screen. L2 stays as "Alternate Controls" for L2 + Y, the lid. |
| melondsds-link | `01-multitap-video-views.patch` (melondsds's), `02-multitap-jit-copies.patch`, `03-multitap-link-name.patch` and `05-multitap-no-stick-cursor.patch` (melondsds's `02`) (an experimental core of its own, melonDS DS Link, on melonDS DS v1.4.0 and its libraries) | Two or more DS see each other's local wireless in piccolo's link cable: the frontend runs one copy of the core per console, each a library of its own on its own thread, and joins them by libretro's netpacket interface, which melonDS DS already speaks. `02`: melonDS's JIT installs one process-wide handler for memory faults (fastmem) per copy, each keeping the one before it; an earlier copy's fault reached the last copy's handler, which read its own `NDS::Current` (nullptr on that thread) and crashed, and a copy that shut down first took the later copies' handler away. Now a handler with no NDS on its thread passes the fault on (Windows: `EXCEPTION_CONTINUE_SEARCH`); on POSIX a copy puts the earlier handler back only while its own is the one installed, else its own stays in the chain passing faults on (the frontend keeps that library loaded while later copies run: piccolo, until the game ends), and a copy started again doesn't install it twice. One copy alone works as before. `03`: `library_name` is "melonDS DS Link"; `MELONDSDS_NAME` is unchanged, so the BIOS, firmware and save folders are melonDS DS's own. |
| melondsds, melondsds-link | `03-multitap-web-iterators.patch` (melondsds), `06-multitap-web-iterators.patch` (melondsds-link) | Emscripten's libc++ wraps `std::array`'s and `std::string_view`'s iterators, where libstdc++ and the NDK's libc++ give plain pointers: the core option lookups take the element's address (`&*`), and `from_chars` and the cheat tokenizer get `data()` pointers. `NetState::GetAdapters`, the `AdapterData` comparison and the pcap flags formatter go under `HAVE_NETWORKING_DIRECT_MODE`, as its only use already is: it names pcap's `AdapterData`, and the web has no direct mode (no shared libraries to load pcap from). Same behaviour on every other platform. Could go upstream. |
| mgba, mgba-link | `02-multitap-game-boy-pad.patch` (mgba), `16-multitap-game-boy-pad.patch` (mgba-link) | The same controller for a Game Boy game, and "Nintendo Game Boy Advance" for the others, declared once the game says which console it is. A Game Boy game no longer lists L, R and the solar sensor. |
| mgba-link | `01`-`05-squirbie-*.patch`, `06-multitap-link.patch`, `07-multitap-link-idle-peer.patch`, `08-multitap-libretro-no-vfs-w32.patch`, `09-multitap-direct-link.patch`, `10-multitap-link-name.patch`, `11-multitap-link-dmg-span.patch`, `12-multitap-link-release.patch`, `13-multitap-link-wanted.patch`, `14-multitap-link-wanted-multi.patch`, `15-multitap-link-state-mode.patch`, `17-multitap-link-mode-option.patch`, `18-multitap-link-state.patch` and `19-multitap-clock.patch` (an experimental core of its own, mGBA Link, pinned to mGBA 0.11.0; work in progress; 07: a Game Boy peer with its serial port off gives 0x00, only a missing one 0xFF; 09: see the next row; 11: a linked frame's span in timing ticks, so a monochrome Game Boy no longer runs at half speed; 12: a release (WAKE_DETACHED) is not a pulled cable, the membership is read again after it; 13: the game clocks a transfer with nobody on the cable and the core says so through Multitap's `RETRO_ENVIRONMENT_EXT_LINK_WANTED` (host-libretro's `libretro_extensions.h`), so the frontend can offer more consoles; 14: the same when a GBA game alone switches to multiplayer or writes SIOCNT in it, as Four Swords looks for the others without ever writing the start bit; 15: after a savestate loads, the GBA link driver takes the SIO mode from the machine, which 01 restores without telling it, so a state saved in multiplayer no longer leaves the cable dead until RESET; 17: the link mode as a core option, see the next row; 18: while a port is attached the savestate ends with the link's own state (the drivers', a Game Boy byte half shifted, both pictures), so two linked consoles can be taken back in the middle of a transfer, for rollback netplay; the core also gives its work RAM as `RETRO_MEMORY_SYSTEM_RAM`; 19: while the frontend holds the clock (`RETRO_ENVIRONMENT_GET_CALENDAR_TIME_INTERFACE`, env 107, of pull request #292 above) the cartridge's clock goes on from the state's time by emulated frames, the same on every device) | The GBA and Game Boy link cable over the frontend's link bus: the experimental link interface (`RETRO_ENVIRONMENT_GET_LINK_INTERFACE`, env 109) of RetroArch pull request #20167, still a draft upstream. `01`-`05` are five GBA serial fixes from Squirbie/handheld-link-cores (`cores/gba-mgba-dual/patches` 0001, 0002, 0010, 0011 and the core part of 0016; MPL-2.0, credited in each patch): savestate-exact lockstep, cycle counters that survive the int32 wrap, a normal-mode start that honours the clock selection and waits for a clock on the external one, VRAM contention and SIO events kept in savestates, and a multiplayer parent that stops its transfer when it writes the start bit back to 0. 0002 is ported (upstream had already changed one of its lines). `06` adds `src/platform/libretro/link_port.{c,h}` (the port's clock, advances, messages applied at their landing tick), `link_gba.{c,h}` (protocol `gba-sio`: multiplayer for up to 4 consoles, normal 8/32-bit; the payloads of RetroXR/mgba's `sio_netlink.c`, which defined the id), `link_gb.{c,h}` (`gb-sio`, the same exchange as SameBoy Link's) and `libretro_link.h` (that pull request's part of libretro.h, MIT). Both ends of a transfer follow the clocking console's verdict (which peers it counted as ready, and what it took from them), never their own timing, and count the transfers; a count out of step is logged as "Link cable: desync at transfer N". While a port is attached each `retro_run` covers one video frame of emulated time and shows the last frame finished; a frontend that doesn't answer env 109 gets mGBA unchanged. Not yet: single-cartridge play, the GameCube (`gba-joy`) and infrared ports. `08` keeps `vfs-w32.c` out of the libretro target: that target has no VDir (`MINIMAL_CORE=2`), but on Windows a glob of `src/platform/windows` brought it in, and the MinGW build failed. Test content: hand-assembled ROMs where two consoles exchange words, run with host-libretro's `libretro_link_pair`. |
| mgba-link (direct link) | `09-multitap-direct-link.patch` and `17-multitap-link-mode-option.patch` (mGBA Link Test joined mGBA Link on 2026-12-26) | `09`: the Game Boy link cable over Multitap's direct link, `RETRO_ENVIRONMENT_EXT_GET_DIRECT_LINK` (host-libretro's `libretro_extensions.h`). The frontend runs both consoles on one thread and a console hands the turn to the other: no link bus. The one behind runs until it is a bound ahead (4096 ticks idle, 2048 in use, 192 after a fast transfer); one that starts a transfer first has the peer catch up to that tick, so it reads the peer's register as it stands. Messages are `gb-sio`'s, stamped where they are sent. A frontend that answers false leaves it on the link bus. Game Boy only. Two consoles, Game Boy Color fast serial: 1.4 ms a frame against 6.2 on the bus. `17`: the core option `mgba_link_mode`, "Game Boy Link Mode (Experimental)" under Input & Auxiliary Devices: Direct (the default) or Link Bus, read when the game loads. |
| sameboy-link | `01-multitap-link.patch`, `02-multitap-link-verdict.patch`, `03-multitap-link-idle-peer.patch`, `04-multitap-link-name.patch`, `05-multitap-link-pending-queue.patch`, `06-multitap-link-wanted.patch`, `07-multitap-link-state.patch`, `08-multitap-clock.patch` (an experimental core of its own, SameBoy Link: a proof of concept; 02: one verdict per transfer, decided by the clocking end, in the byte layout Gambatte Link and mGBA Link use; 03: a peer with its serial port off gives 0x00, only a missing one 0xFF; 05: a queue of 128 pending messages, as Gambatte Link's, for a Game Boy Color's fast serial; 06: the game clocks a transfer with nobody on the cable and the core says so through Multitap's `RETRO_ENVIRONMENT_EXT_LINK_WANTED` (host-libretro's `libretro_extensions.h`), so the frontend can offer more consoles; 07: while the port is attached the savestate ends with the driver's state, the pad as the button bounce last saw it and both pictures, so two linked consoles can be taken back in the middle of a transfer, for rollback netplay; 08: while the frontend holds the clock (env 107) the cartridge's clock goes on from the state's time by emulated cycles, and RESET fills the memory with the same bytes on every device) | The Game Boy link cable over the frontend's link bus: the experimental link interface (`RETRO_ENVIRONMENT_GET_LINK_INTERFACE`, env 109) of RetroArch pull request #20167, still a draft upstream. Adds `libretro/libretro_link.h` (that pull request's part of libretro.h, MIT) and `libretro/link_sio.{c,h}` (ours, MIT): protocol `gb-sio` as the pull request's `PROTOCOLS.md` defines it (Gambatte's), mapped onto SameBoy's serial bit callbacks. With one Game Boy per instance and a frontend that answers env 109, each `retro_run` covers one Game Boy frame of emulated time (140448 ticks of 8 MHz) instead of running to a vblank, and shows the last picture finished; a frontend that doesn't answer (RetroArch today) gets SameBoy unchanged. Not yet: infrared. Test content: `smoke/gb_link.asm` (two consoles exchange bytes), run with host-libretro's `libretro_link_pair`. |
| snes9x | `input-descriptors.patch` | snes9x described only the joypad (`SET_INPUT_DESCRIPTORS`: 12 buttons on 8 ports), so a frontend couldn't tell which parts of the SNES Mouse or the lightguns a game uses (piccolo's remapper would ask for a wheel the SNES Mouse doesn't have). The patch adds descriptors for every other device in `SET_CONTROLLER_INFO`, each under its own device id (subclass included) and only on the ports that offer it: Multitap (the tap's first pad, ports 1-2), SNES Mouse (X, Y, left, right; ports 1-2), Super Scope (aim, Fire, Cursor, Turbo, Pause, Aim Offscreen; port 2), Justifier (aim, Trigger, Start, Aim Offscreen, Offscreen Shot; port 2, the second gun on port 3) and M.A.C.S. Rifle (aim, Trigger; port 2). Descriptors only: input handling is unchanged, and frontends that look only at joypad descriptors (RetroArch) see the same list as before. Written in upstream's style, to be offered to libretro/snes9x. |
| snes9x | `obsolete-core-options.patch` | Two core options do what the frontend should: Light Gun Mode (aim with touch instead of the light gun input) and Super Scope Reverse Trigger Buttons (swap Fire and Cursor, a remap). They move to a new OBSOLETE category, always shown, so they can still be checked if needed; nothing else changes (defaults, behavior, the crosshair and color options under Light Gun). Multitap-only, not for upstream. |
| supafaust | `01-multitap-web-no-affinity.patch` | The web build leaves `PTHREAD_AFFINITY_NP` undefined (in `mednafen/config.h`), as Android and Apple already do: Emscripten's pthreads have no `pthread_getaffinity_np` or `pthread_setaffinity_np`. The threads still run; only pinning them to a CPU is gone. Other platforms are unchanged. |

Every other core is built from upstream as it is.

Locally (Linux):

```sh
git clone --recursive https://github.com/multitap-org/cores.git
scripts/build-core.sh sameboy linux && scripts/smoke.sh sameboy linux
ANDROID_NDK_ROOT=~/Android/ndk/android-ndk-r30 scripts/build-core.sh sameboy android-arm64-v8a
```

The scripts are MIT (LICENSE); every core keeps its own license.
