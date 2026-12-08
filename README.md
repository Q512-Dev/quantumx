# QuantumX 1.0.1 — Q512 CPU miner

**QuantumX 1.0.1 (based on XMRig 6.27.0 + rx/q512 by Kobold Pool)**

QuantumX is a branded distribution of [koboldpool/xmrig-q512 v6.27.0-q512.1](https://github.com/koboldpool/xmrig-q512/releases/tag/v6.27.0-q512.1),
which is XMRig 6.27.0 with the `rx/q512` algorithm added for the Q512 coin. It is CPU-only and
mines with the `rx/q512` algorithm.

**QuantumX only mines Q512 (rx/q512). It refuses jobs for any other algorithm, so a pool can't redirect your hash.**
If a pool sends a job or login result for another algorithm, QuantumX logs
`QuantumX: pool sent non-Q512 algo <algo>, refusing` and disconnects instead of mining it. A pool
`"algo"` or `"coin"` setting in the config file or on the command line that is not `rx/q512` is
ignored, and the offline benchmark (`--bench`) only runs `rx/q512`. The other algorithm families
(CryptoNight-Lite/Heavy/Pico/UPX2, Argon2, KawPow, GhostRider) are disabled at build time, and the
other RandomX variants (`rx/0`, `rx/v2`, ...) can no longer be selected by name.

- **Donation / dev fee: 0%.** The default and minimum donate level are both 0 (inherited from
  Kobold's build, `src/donate.h`). No wallet address is built into the miner.
- **Licence: GNU GPL v3 or later** (see `LICENSE`). Attribution for XMRig and for Kobold Pool's
  `rx/q512` changes is kept in `NOTICE`, in the source headers and in the upstream README
  (`README-upstream-xmrig.md`).
- QuantumX is an independent distribution name. It is not an official XMRig or Kobold Pool product.

Compared with Kobold's v6.27.0-q512.1 source, the code changes are branding (program name,
Windows version info, output file name, one `--help` line) and the rx/q512-only enforcement
described above, plus the QuantumX launchers, example config and build scripts in `packaging/`.
The RandomX / rx/q512 hashing code is untouched.
See `NOTICE` for the exact list of changes.

## Downloads

| Package | Contents |
|---|---|
| `QuantumX-1.0.1-windows-x64.zip` | `QuantumX.exe`, `Start-QuantumX.bat`, `quantumx.json.example`, `LICENSE`, `NOTICE`, `README.md` |
| `QuantumX-1.0.1-linux-x64.tar.gz` | `QuantumX`, `start-quantumx.sh`, `quantumx.json.example`, `LICENSE`, `NOTICE`, `README.md` |
| `QuantumX-1.0.1-source.tar.gz` | Corresponding source (this repository) |
| `SHA256SUMS` | SHA-256 checksums of the packages above |

Check a download with `sha256sum -c SHA256SUMS` (Linux) or
`Get-FileHash .\QuantumX-1.0.1-windows-x64.zip` (Windows PowerShell).

## Quick start

### Windows x64
1. Unzip `QuantumX-1.0.1-windows-x64.zip` into a folder.
2. Double-click `Start-QuantumX.bat`. On the first run it creates `quantumx.json` from
   `quantumx.json.example` and opens it in Notepad.
3. Replace `YOUR_Q512_ADDRESS` with your Q512 wallet address, save, close Notepad.
4. Double-click `Start-QuantumX.bat` again to start mining.

Windows may show a SmartScreen prompt because the exe is not code-signed. Check the SHA-256
against `SHA256SUMS` first.

### Linux x64
1. Extract: `tar -xzf QuantumX-1.0.1-linux-x64.tar.gz && cd QuantumX-1.0.1-linux-x64`
2. Run `./start-quantumx.sh`. On the first run it creates `quantumx.json` from
   `quantumx.json.example` and stops.
3. Edit `quantumx.json` and replace `YOUR_Q512_ADDRESS` with your Q512 wallet address.
4. Run `./start-quantumx.sh` again to start mining.

The Linux binary is statically linked with musl libc, so it runs on any recent x86-64
distribution, and host-name lookups do not depend on the host's glibc version.

## Configuration

`quantumx.json.example` points at Kobold Pool's public PPLNS endpoint with a placeholder address:

```
"algo": "rx/q512",
"url":  "q512.koboldpool.com:3880",
"user": "YOUR_Q512_ADDRESS.quantumx01"
```

- Replace `YOUR_Q512_ADDRESS` with your own Q512 address (starts with `q51`).
- `.quantumx01` is the worker name; change it as you like.
- Solo mining on Kobold Pool: use port `3890`.
- All normal XMRig command-line options and config settings work, except that only `rx/q512` is
  accepted as the algorithm. Run `QuantumX --help`
  (Linux) or `QuantumX.exe --help` (Windows) to list them.

Do not expose the HTTP API to the public internet.

## Windows Defender / antivirus

Windows Defender and other antivirus programs commonly flag XMRig-based miners, and QuantumX is
built on XMRig. These are generic coin-miner detections that match mining software in general, so
they are false positives, not a sign that something was added to the miner.

Before you allow the file, check that it is the real release:
1. Download `QuantumX-1.0.1-windows-x64.zip` and `SHA256SUMS` from the release page.
2. In PowerShell, run `Get-FileHash .\QuantumX-1.0.1-windows-x64.zip` and compare the hash with
   the one in `SHA256SUMS`. Only continue if they match.

If you trust the file after checking the hash, the suggested way to keep it is a dedicated folder
exclusion:
1. Create a folder such as `C:\QuantumX` and keep only the miner files there.
2. In Windows Security, open **Virus & threat protection**, then **Manage settings** (under
   Virus & threat protection settings), then **Add or remove exclusions**, then **Add an exclusion**,
   then **Folder**, and pick `C:\QuantumX`.
3. Extract the zip into that folder.

Do not turn off real-time protection for the whole system; a folder exclusion keeps protection on
everywhere else.

## Tested

- **Windows 10/11 x64:** shares accepted on a community pool.
- **Ubuntu x64:** shares accepted on a community pool, connecting by host name.

The Linux binary is the static musl build (see "Building from source").

## MSR mod

The RandomX MSR mod can raise hashrate. It needs Administrator rights on Windows and root on
Linux. On Linux it is also blocked when Secure Boot lockdown is active. If the MSR mod cannot be
applied, the miner prints `FAILED TO APPLY MSR MOD, HASHRATE WILL BE LOW` and keeps mining
normally, just a bit slower. This is harmless.

## Building from source

The repository root is the miner source (xmrig-q512 v6.27.0-q512.1 plus the QuantumX branding).
The scripts below download and build the static dependencies (libuv 1.53.0, hwloc 2.15.0,
OpenSSL 3.5.9) into a local `compile-*/deps-prefix` folder, then build the miner.

### Linux x64 (static musl)
Debian/Ubuntu prerequisites (host tools only; the musl cross compiler is downloaded by the script):
```
sudo apt install -y build-essential cmake perl curl
```
```
./packaging/linux/build-quantumx.sh
```
Output: `release-files/QuantumX-linux-x64/`. The script downloads the musl.cc
`x86_64-linux-musl-cross` toolchain (GCC 11.2.1, checked against a pinned SHA-256) and builds
static musl versions of libuv, hwloc, OpenSSL, zlib and zstd. The result is fully static, with no
program interpreter and no shared-library dependencies.

### Windows x64 (cross-compiled from Linux with MinGW-w64)
Debian/Ubuntu prerequisites:
```
sudo apt install -y build-essential cmake perl curl gcc-mingw-w64-x86-64 g++-mingw-w64-x86-64
```
```
./packaging/windows/build-quantumx.sh
```
Output: `release-files/QuantumX-windows-x64/`. The script uses the posix-thread variant of
MinGW-w64 and links the C/C++ runtime and dependencies statically.

You can also build natively on Windows with MSYS2 (UCRT64), using static libraries for libuv,
hwloc and OpenSSL and `-DBUILD_STATIC=ON`.

## Offline self-test (no pool connection)

The built-in RandomX benchmark works with `rx/q512` and does not connect to any pool when run
without `--submit`:
```
./QuantumX --bench=1M -a rx/q512
```
It prints a `hash sum` when finished (press Ctrl+C to exit). The same command on Kobold's
xmrig-q512 binary gives the same hash sum.

## Upstream documentation

XMRig's own README is kept as `README-upstream-xmrig.md`; further docs are in `doc/`.
Kobold's `rx/q512` patch and the upstream release checksums are in `upstream/`.
