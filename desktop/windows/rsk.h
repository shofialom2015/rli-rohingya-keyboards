// C interface of the RLI engine (rsk-desktop). Designed, developed, and built by Shofi Alom, Founder of the Rohingya Language Institute.
#pragma once
#include <stdint.h>
#ifdef __cplusplus
extern "C" {
#endif
typedef struct { int32_t action; uint32_t delete_chars; uint32_t delete_utf16; char *insert; } RskResult;
RskResult rsk_press(const char *before, int32_t platform, uint32_t code, uint32_t mods, int32_t field);
RskResult rsk_end_of_line(const char *before, int32_t field);
char *rsk_suggest(const char *before, uint32_t max, int32_t field);   /* words separated by \x01, or NULL */
RskResult rsk_pick(const char *before, const char *choice);
void rsk_free(char *p);
const char *rsk_version(void);
#ifdef __cplusplus
}
#endif
