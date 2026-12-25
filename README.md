# FastEditor

A small Qt Quick text editor.

## Build

Requires Qt 6.3+ (Core, Quick, QML, Quick Dialogs/Controls) and CMake 3.21+.

### Linux (self-contained folder + tarball)

```bash
./build.sh
```

Requires `patchelf`. Output:

- `dist/FastEditor-<version>-linux-<arch>/FastEditor`
- `dist/FastEditor-<version>-linux-<arch>.tar.gz`

The folder bundles Qt libraries, plugins, and QML modules next to the binary, so
it can be copied to another machine and run directly.

### Windows (self-contained folder + zip)

Run from a Qt/MSVC developer prompt (or pass the Qt kit path):

```bat
build-windows.cmd C:\Qt\6.8.0\msvc2022_64
```

or from PowerShell:

```powershell
.\build-windows.ps1 -QtDir C:\Qt\6.8.0\msvc2022_64
```

Output:

- `dist\windows\bin\FastEditor.exe` (with Qt DLLs/plugins/QML deployed)
- `dist\FastEditor-windows-x64.zip`

If `QT_DIR` is set in the environment, plain `build-windows.cmd` works too.

### Manual CMake

```bash
cmake -S . -B build -DCMAKE_BUILD_TYPE=Release
cmake --build build
./build/bin/FastEditor
```
