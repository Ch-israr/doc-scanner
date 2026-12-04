/// Hand-written bindings for `src/scanner_engine.h`.
library;

import 'dart:ffi';

import 'package:ffi/ffi.dart';

final class SeEngine extends Opaque {}

@Native<Pointer<Utf8> Function()>(symbol: 'se_version')
external Pointer<Utf8> seVersion();

@Native<Int32 Function(Pointer<Pointer<SeEngine>>)>(symbol: 'se_engine_create')
external int seEngineCreate(Pointer<Pointer<SeEngine>> outEngine);

@Native<Int32 Function(Pointer<SeEngine>, Pointer<Int32>)>(
  symbol: 'se_engine_self_test',
)
external int seEngineSelfTest(Pointer<SeEngine> engine, Pointer<Int32> outValue);

@Native<Int32 Function(Pointer<SeEngine>)>(symbol: 'se_engine_destroy')
external int seEngineDestroy(Pointer<SeEngine> engine);

const seOk = 0;
const seNotFound = 4;

final class SeQuad extends Struct {
  @Array(8)
  external Array<Float> points;
}

@Native<
  Int32 Function(
    Pointer<SeEngine>,
    Pointer<Uint8>,
    Int32,
    Int32,
    Pointer<SeQuad>,
    Pointer<Float>,
  )
>(symbol: 'se_detect_document')
external int seDetectDocument(
  Pointer<SeEngine> engine,
  Pointer<Uint8> rgba,
  int width,
  int height,
  Pointer<SeQuad> outQuad,
  Pointer<Float> outConfidence,
);

@Native<Int32 Function(Pointer<SeQuad>, Pointer<Int32>, Pointer<Int32>)>(
  symbol: 'se_warp_size',
)
external int seWarpSize(
  Pointer<SeQuad> quad,
  Pointer<Int32> outWidth,
  Pointer<Int32> outHeight,
);

@Native<
  Int32 Function(
    Pointer<SeEngine>,
    Pointer<Uint8>,
    Int32,
    Int32,
    Pointer<SeQuad>,
    Pointer<Uint8>,
    Int32,
    Int32,
  )
>(symbol: 'se_warp_perspective')
external int seWarpPerspective(
  Pointer<SeEngine> engine,
  Pointer<Uint8> rgba,
  int width,
  int height,
  Pointer<SeQuad> quad,
  Pointer<Uint8> outRgba,
  int outWidth,
  int outHeight,
);
