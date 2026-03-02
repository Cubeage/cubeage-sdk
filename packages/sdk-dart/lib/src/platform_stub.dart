/// Platform stub for web targets (dart2js / Wasm).
///
/// On web there is no `dart:io`, so [detectPlatform] always returns `'web'`.
library;

String detectPlatform() => 'web';
