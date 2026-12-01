## [2.0.1](https://github.com/cegme/outliner/compare/v2.0.0...v2.0.1) (2026-12-01)

## [2.0.0](https://github.com/cegme/outliner/compare/v1.3.0...v2.0.0) (2026-12-01)


### ⚠ BREAKING CHANGES

* the plugin, commands, options, <Plug> names and default mappings are renamed from mdoutline to outliner. Update g:mdoutline_* settings to g:outliner_*, :MDOutline* commands to :Outliner*, and <Leader>mo and <Leader>mf to <Leader>ot and <Leader>of.

### Features

* rename to outliner, add LaTeX support and a landing page ([12508db](https://github.com/cegme/outliner/commit/12508db592eb222c36f6d3d90401c162a8ff66a4))

## [1.3.0](https://github.com/cegme/mdoutline/compare/v1.2.1...v1.3.0) (2026-12-01)


### Features

* add focus option and rewrite outline lifecycle handling ([b35570f](https://github.com/cegme/mdoutline/commit/b35570fe3b7c606267f6372cccf36a89415f903d))

## [1.2.1](https://github.com/cegme/mdoutline/compare/v1.2.0...v1.2.1) (2025-09-01)

## [1.2.0](https://github.com/cegme/mdoutline/compare/v1.1.3...v1.2.0) (2025-08-29)


### Features

* auto-close MDOutline buffer when last main buffer is closed ([74b89c5](https://github.com/cegme/mdoutline/commit/74b89c5b32eb798b8b2966fe8d0fb25cba8c5f83))

## [1.1.3](https://github.com/cegme/mdoutline/compare/v1.1.2...v1.1.3) (2025-08-28)

## [1.1.2](https://github.com/cegme/mdoutline/compare/v1.1.1...v1.1.2) (2025-08-28)


### Bug Fixes

* rewrite help text function to use explicit list construction ([b92a33d](https://github.com/cegme/mdoutline/commit/b92a33d5d3b4ca031820c6f55991ea1bb0d71e7e))

## [1.1.1](https://github.com/cegme/mdoutline/compare/v1.1.0...v1.1.1) (2025-08-28)


### Bug Fixes

* remove trailing space in help text causing VimScript syntax error ([9281c59](https://github.com/cegme/mdoutline/commit/9281c59aa7d6506b4438c9d8f6a822afd24b3276))

## [1.1.0](https://github.com/cegme/mdoutline/compare/v1.0.1...v1.1.0) (2025-08-28)


### Features

* enhance semantic release workflow and fix buffer management ([aa3f582](https://github.com/cegme/mdoutline/commit/aa3f5828c0725fe85fb2dc1051ae5db8df52edb4))

## [1.0.1](https://github.com/cegme/mdoutline/compare/v1.0.0...v1.0.1) (2025-08-28)


### Bug Fixes

* prevent window splitting error during buffer operations ([0eb1c8a](https://github.com/cegme/mdoutline/commit/0eb1c8a30c713ce0cfc465b33cef30022d4cf82d))
* resolve buffer closing errors and improve cleanup logic ([f44190a](https://github.com/cegme/mdoutline/commit/f44190ab9ae69567cc605b5081cdc2a5437b21be))

## 1.0.0 (2025-08-28)


### Features

* add help system and improve user experience ([3190e88](https://github.com/cegme/mdoutline/commit/3190e88e873cbd679864914d4feafec10a590d6f))
* add initial MDOutline vim plugin ([15fed06](https://github.com/cegme/mdoutline/commit/15fed06ecdf3ddc7b771de74e04a19c08d0d7778))


### Bug Fixes

* regenerate lock file to resolve missing dependencies ([d6b3b16](https://github.com/cegme/mdoutline/commit/d6b3b16d64364897b659525a0aa7c6dc7b62311f))
