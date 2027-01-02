// Windows test: the engine inside the DLL build answers every Windows virtual-key of the layout.
// Prints one line per key: VK, plain, Shift (UTF-8 hex). Run under Windows or Wine.
#include <stdio.h>
#include <stdint.h>
#include "../rsk.h"
static void hex(const char *s) { if (!s) { printf("-"); return; } for (; *s; s++) printf("%02X", (unsigned char)*s); }
int main(void) {
  int vks[] = {0xC0,0x31,0x32,0x33,0x34,0x35,0x36,0x37,0x38,0x39,0x30,0xBD,0xBB,0x51,0x57,0x45,0x52,0x54,0x59,0x55,0x49,0x4F,0x50,0xDB,0xDD,0xDC,
               0x41,0x53,0x44,0x46,0x47,0x48,0x4A,0x4B,0x4C,0xBA,0xDE,0x5A,0x58,0x43,0x56,0x42,0x4E,0x4D,0xBC,0xBE,0xBF,
               0x60,0x61,0x62,0x63,0x64,0x65,0x66,0x67,0x68,0x69};
  for (unsigned i = 0; i < sizeof vks / sizeof *vks; i++) {
    printf("%02X", vks[i]);
    for (uint32_t m = 0; m < 4; m++) {
      RskResult r = rsk_press("", 0, vks[i], m, 0);
      printf(" %d:", r.action); hex(r.action == 2 ? r.insert : NULL); rsk_free(r.insert);
    }
    printf("\n");
  }
  RskResult r = rsk_press("\xF0\x90\xB4\x9D\xF0\x90\xB4\x81", 0, 0x20, 0, 0);   // A Ba + Space -> Sakin + space
  printf("SAKIN %d:", r.action); hex(r.insert); rsk_free(r.insert); printf("\n");
  return 0;
}
