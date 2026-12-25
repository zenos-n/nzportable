# NZPortable for Nix

Native Linux package for [Nazi Zombies: Portable](https://github.com/nzp-team/nzportable).
Builds the pinned Vril engine and QuakeC game code, then assembles the pinned PC
and common assets. Compiled maps and spawn zones are preserved from the verified
2026-12-24 upstream nightly; maps/provenance.json records the archive checksum,
asset source revision and individual checksums. It does not depend on replaceable nightly release URLs.

Upstream NZ:P Team owns the engine/game source and assets. Engine and game code
are GPLv2; assets are CC BY-SA 4.0. Their original license files are installed in
`share/doc/nzportable`. Source revisions and hashes are recorded in package.nix. The engine’s local
rsqrt helper is renamed for compatibility with glibc 2.42.

The launcher copies game files to `~/.private/state/gay.nzp.nzportable/nzp`.
Install custom maps in its `maps/` directory. Upgrades refresh unmodified bundled
files and preserve configuration, local edits, and added files. Old files are
never pruned. If upgrading from the old symlink-based launcher, copy any personal
files from `$XDG_DATA_HOME/nzportable/nzp` manually.

This packaging repository is licensed under MIT.
