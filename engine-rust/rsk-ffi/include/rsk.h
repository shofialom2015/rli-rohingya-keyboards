// C interface of the Rohingya Script keyboard engine (Rust, rsk-core). Text = arrays of Unicode scalar values.
#pragma once
#include <stddef.h>
#include <stdint.h>
typedef struct { uint32_t delete_count; uint32_t insert_len; uint8_t sakin_added; uint32_t message_len; } RskEdit;
RskEdit rsk_put(const uint32_t *before, size_t before_len, const uint32_t *input, size_t input_len, uint8_t plain,
                uint32_t *out_insert, size_t insert_cap, uint8_t *out_message, size_t message_cap);
size_t rsk_delete_len(const uint32_t *before, size_t before_len);
size_t rsk_step_back(const uint32_t *before, size_t before_len);
size_t rsk_step_forward(const uint32_t *after, size_t after_len);
size_t rsk_prepare(void);
size_t rsk_suggest(const uint32_t *before, size_t before_len, size_t max, uint32_t *out, size_t out_cap, uint32_t *lens, size_t lens_cap);
size_t rsk_calc(const uint32_t *before, size_t before_len, uint32_t *out, size_t out_cap);
