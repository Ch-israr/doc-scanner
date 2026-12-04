#ifndef SCANNER_ENGINE_H_
#define SCANNER_ENGINE_H_

#include <stdint.h>

#if defined(_WIN32)
#define SE_EXPORT __declspec(dllexport)
#else
#define SE_EXPORT __attribute__((visibility("default"))) __attribute__((used))
#endif

#ifdef __cplusplus
extern "C" {
#endif

/* Status codes are part of the ABI: append only, never renumber. */
#define SE_OK 0
#define SE_ERROR_INVALID_ARGUMENT 1
#define SE_ERROR_OUT_OF_MEMORY 2
#define SE_ERROR_INTERNAL 3
#define SE_NOT_FOUND 4

#define SE_SELF_TEST_VALUE 42

typedef struct se_engine se_engine;

/* Corners in source pixels, clockwise: top-left, top-right, bottom-right,
 * bottom-left, as x,y pairs. */
typedef struct se_quad {
  float points[8];
} se_quad;

/* Returns a static string. The caller must not free it. */
SE_EXPORT const char* se_version(void);

/* Creates an engine. On success the caller owns *out_engine. */
SE_EXPORT int32_t se_engine_create(se_engine** out_engine);

/* Writes SE_SELF_TEST_VALUE to *out_value. */
SE_EXPORT int32_t se_engine_self_test(const se_engine* engine,
                                      int32_t* out_value);

/* Looks for a four-sided page in an RGBA8888 image (stride = width * 4).
 * Returns SE_NOT_FOUND, leaving the outputs zeroed, when no convincing quad
 * exists. out_confidence is the fraction of the outline backed by edges. */
SE_EXPORT int32_t se_detect_document(const se_engine* engine,
                                     const uint8_t* rgba, int32_t width,
                                     int32_t height, se_quad* out_quad,
                                     float* out_confidence);

/* Suggests the size of the flattened page for a convex quad. */
SE_EXPORT int32_t se_warp_size(const se_quad* quad, int32_t* out_width,
                               int32_t* out_height);

/* Maps the quad onto out_rgba, which holds out_width * out_height * 4 bytes. */
SE_EXPORT int32_t se_warp_perspective(const se_engine* engine,
                                      const uint8_t* rgba, int32_t width,
                                      int32_t height, const se_quad* quad,
                                      uint8_t* out_rgba, int32_t out_width,
                                      int32_t out_height);

/* Releases an engine. The pointer is invalid afterwards. */
SE_EXPORT int32_t se_engine_destroy(se_engine* engine);

#ifdef __cplusplus
}
#endif

#endif /* SCANNER_ENGINE_H_ */
