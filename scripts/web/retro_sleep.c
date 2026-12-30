/* retro_sleep for the web build of a core that uses libretro-common's
 * retro_timers.h: on Emscripten it only declares it, "defined in frontend"
 * (RetroArch does). Weak, so a frontend's own definition, or another core's
 * copy in the same wasm, wins without a clash. */
#include <unistd.h>

__attribute__((weak)) void retro_sleep(unsigned msec)
{
    usleep(1000u * msec);
}
