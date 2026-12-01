# Actual Mac original directory producer reference

D4M input for Windows D4W. `macos-directory-stream-reference.txt` contains one `tree.stream` hex field captured directly from `CoreDirectoryProducer` running original staged `MessageCenter.sendDirectory` and `sendFileHeader`. The producer subclasses only source fd/body I/O and routes the original methods' bytes to a bounded sink. This is an actual tree output, not concatenated hand-written headers. It is plaintext before the existing CTR channel, not a captured encrypted Windows stream.

Fixture text SHA256 `dedbe6612cdbced38b3ab32d706f54fad7a48b0bfe064044888368c4e59257e8`; decoded tree SHA256 `3497aded817b265c8f39020f906c99b28dc9282908096b4324fcb05aa5232ee8`; length 394 bytes. Header creation/modify times are captured temporary-fixture metadata and need not repeat on regeneration. Normal CI reads this fixed export; it does not overwrite it.

Expected root `目录 资料 👋`; nested directory `嵌套/empty` is empty; files `嵌套/中文 文件.bin` = UTF8 `directory fixture` (17 bytes), `zero.bin` = zero bytes, `a_b.bin` = ASCII `colon` (5 bytes). Source filename `a:b.bin` was formatted with original double-colon escaping and is normalized to underscore by the original Mac parser. Windows should report its actual decoder behavior rather than assume this normalization; Windows illegal source colon names are not required. Body total22, headers excluded. Parent markers close each level and root.

Generation actually executed after compiling the real producer test with the original production archive:

```
build/ipmsg-core/directory-producer-test tests/protocol/macos-directory-stream-reference.txt
```

`DirectoryProducerTests.cpp` also verifies the output through the staged sink, bounded cancellation/join and source-change/link rejection. `DirectorySinkTests.cpp` replays the fixed export independently to owned temporary disk and compares expected bytes. No production Store/client/LAN/user directory is involved. Full source/head SHA follows the D consolidated PR110 commit containing this fixture.

Windows D4W should run the original `DecodeDirEntry` against each actual header, respect body sizes and record observed colon handling, tree boundary and contents. This fixture does not replace the requested actual Windows `SendDirFile` output. Do not regenerate a synthetic tree and label it this capture. No per-step full CI is required; the completed D milestone alone receives `ci:full`.
