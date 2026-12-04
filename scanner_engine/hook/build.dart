import 'package:code_assets/code_assets.dart';
import 'package:hooks/hooks.dart';
import 'package:native_toolchain_c/native_toolchain_c.dart';

void main(List<String> args) async {
  await build(args, (input, output) async {
    final builder = CBuilder.library(
      name: input.packageName,
      // Must match the library that declares the @Native bindings.
      assetName: 'src/scanner_engine_bindings.dart',
      sources: [
        'src/scanner_engine.cpp',
        'src/detector.cpp',
        'src/warp.cpp',
      ],
      includes: ['src'],
      language: Language.cpp,
      std: 'c++17',
      // Link the C++ runtime statically on Android so that no separate
      // libc++_shared.so has to be bundled. Revisit when adding OpenCV.
      cppLinkStdLib: input.config.code.targetOS == OS.android
          ? 'c++_static'
          : null,
      libraries: [if (input.config.code.targetOS == OS.android) 'c++abi'],
    );
    await builder.run(input: input, output: output);
  });
}
