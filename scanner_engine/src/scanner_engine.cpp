#include "scanner_engine.h"

#include <new>

// Future OpenCV state belongs in this struct. C++ exceptions must never cross
// the C boundary: any function that can throw has to catch and return a status.
struct se_engine {
  int32_t self_test_value;
};

extern "C" {

const char* se_version(void) { return "0.2.0"; }

int32_t se_engine_create(se_engine** out_engine) {
  if (out_engine == nullptr) return SE_ERROR_INVALID_ARGUMENT;
  *out_engine = new (std::nothrow) se_engine{SE_SELF_TEST_VALUE};
  return *out_engine != nullptr ? SE_OK : SE_ERROR_OUT_OF_MEMORY;
}

int32_t se_engine_self_test(const se_engine* engine, int32_t* out_value) {
  if (engine == nullptr || out_value == nullptr) {
    return SE_ERROR_INVALID_ARGUMENT;
  }
  *out_value = engine->self_test_value;
  return SE_OK;
}

int32_t se_engine_destroy(se_engine* engine) {
  if (engine == nullptr) return SE_ERROR_INVALID_ARGUMENT;
  delete engine;
  return SE_OK;
}

}  // extern "C"
