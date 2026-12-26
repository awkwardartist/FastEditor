# FastEditor

## Description

A small Qt Quick text editor.

## Setup

### Installation (Windows)

- Download FastEditor-x.x.x-windows-x64.zip from the latest release
- Extract the downloaded zip file
- In the resulting folder, double-click `install.cmd` (May just show as "install" for some)

After install is completed, you should find a FastEditor shortcut on your desktop. FastEditor is now installed.

### Installation (Linux)

- Download FastEditor-x.x.x-linux-x86_64.tar.gz from the latest release
- Extract the file (e.g. with `tar xzvf path/to/FastEditor-x.x.x-linux-x86_64.tar.gz`)
- In the resulting folder, run `install.sh`.

### Build from Source (Windows)

Windows requires no dependencies to build from source, the build script fetches them
automatically.

- Clone the source code, or extract a source zip.
- Open the folder and double-click `build-windows.cmd` (**NOTE**: NOT `build-windows.ps1`, only the .cmd)
- If prompted, restart computer and relaunch `build-windows.cmd` (Visual Studio build tools requires a restart on install).
- Extract the zip at `dist/FastEditor-x.x.x-windows-x64.zip`.
- In the resulting folder, run `install.cmd`.

### Build from Source (Linux)

Requires QtQuick and its dependencies.

```bash
# build source
git clone https://github.com/awkwardartist/FastEditor.git
cd FastEditor
./build.sh

# install FastEditor
cd dist
tar xzvf FastEditor*-linux-x86_64.tar.gz
FastEditor*-linux-x86_64/install.sh
```
