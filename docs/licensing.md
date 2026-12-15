# Licensing status

No project-wide license was found in the tracked files, manifest or Git history reviewed through `4678b20`. This applies to both the standalone application and the integrated widget. Public visibility alone [does not grant general reuse rights](https://choosealicense.com/no-permission/). The maintainer needs to confirm ownership and contributor permissions before adopting a license.

## Runtime and assets

- Both hosts load system Quickshell and Qt modules. The inspected packages identify Quickshell as LGPL-3.0-only and Qt Declarative as offering multiple licensing options. The installers do not ship these libraries. Distributors bundling them should check each module's terms, including [LGPL notices, source availability and user replacement rights](https://www.qt.io/development/open-source-lgpl-obligations).
- The widget imports Omarchy shell components from the installed system (Omarchy package metadata lists MIT). The standalone bundle substitutes its own adapters. Preserve applicable copyright and permission notices if copying MIT-covered shell code.
- The tracked PNGs are [renderer verification captures](../prototype/verification-4.6/README.md) with a [local test backdrop](../prototype/verification-4.6/page.html). No bundled album covers, font files or third-party runtime binaries were found. Check rights to visible third-party content before reusing captures in promotion.

## Third-party notice for Hyprglass

The optional [popup renderer setup](../prototype/README.md) uses two patches containing upstream source context. Both pinned versions, [0.56](https://github.com/hyprnux/hyprglass/blob/7fc328064c63d9fbaaac8d8204eadf85dcdeae19/LICENSE) and [0.57](https://github.com/hyprnux/hyprglass/blob/309fffbbbbaac5f1c32791594d4e6e2d73d4ceca/LICENSE), carry the same notice, previously absent here. Retain it with redistributed source and include it in accompanying materials for patched binaries. It applies to Hyprglass only.

```text
BSD 3-Clause License

Copyright (c) 2025, Jeremy Trufier

Redistribution and use in source and binary forms, with or without
modification, are permitted provided that the following conditions are met:

1. Redistributions of source code must retain the above copyright notice, this
   list of conditions and the following disclaimer.

2. Redistributions in binary form must reproduce the above copyright notice,
   this list of conditions and the following disclaimer in the documentation
   and/or other materials provided with the distribution.

3. Neither the name of the copyright holder nor the names of its
   contributors may be used to endorse or promote products derived from
   this software without specific prior written permission.

THIS SOFTWARE IS PROVIDED BY THE COPYRIGHT HOLDERS AND CONTRIBUTORS "AS IS"
AND ANY EXPRESS OR IMPLIED WARRANTIES, INCLUDING, BUT NOT LIMITED TO, THE
IMPLIED WARRANTIES OF MERCHANTABILITY AND FITNESS FOR A PARTICULAR PURPOSE ARE
DISCLAIMED. IN NO EVENT SHALL THE COPYRIGHT HOLDER OR CONTRIBUTORS BE LIABLE
FOR ANY DIRECT, INDIRECT, INCIDENTAL, SPECIAL, EXEMPLARY, OR CONSEQUENTIAL
DAMAGES (INCLUDING, BUT NOT LIMITED TO, PROCUREMENT OF SUBSTITUTE GOODS OR
SERVICES; LOSS OF USE, DATA, OR PROFITS; OR BUSINESS INTERRUPTION) HOWEVER
CAUSED AND ON ANY THEORY OF LIABILITY, WHETHER IN CONTRACT, STRICT LIABILITY,
OR TORT (INCLUDING NEGLIGENCE OR OTHERWISE) ARISING IN ANY WAY OUT OF THE USE
OF THIS SOFTWARE, EVEN IF ADVISED OF THE POSSIBILITY OF SUCH DAMAGE.

```
