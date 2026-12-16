# Licensing

The [MIT License](../LICENSE) covers original Omarchy Glass Player code that Gebremariam Birhanu has the right to license, including the widget, standalone app and original patch contributions. Third-party code and assets retain their own terms.

## Provenance and redistribution

The history through `05bc742` lists Gebremariam Birhanu as the only author of non-merge commits. The name Gebre appears on merges with the same email. No separate contributor claims or conflicting grants were identified. Git history alone cannot establish the origin of every snippet or rights to content visible in screenshots.

- Keep the MIT copyright and permission notice with copies or substantial portions of the player. The [widget instructions](../README.md#install-the-omarchy-plugin) and [standalone bundle](../standalone/bundle) include `LICENSE`.
- Keep both notices in the [0.56 patch](../prototype/hyprglass-liquidness.patch) and [0.57 patch](../prototype/hyprglass-liquidness-0.57.patch). When distributing patched source, retain the upstream license and the MIT notice for the changes. For patched binaries, ship both notices in the package documentation or accompanying materials. Do not imply upstream endorsement.
- Neither standard player installation bundles Hyprglass. Packages that add it must also include its notice.

## Runtime and assets

- Both hosts load system Quickshell and Qt modules. The inspected packages identify Quickshell as LGPL-3.0-only and Qt Declarative as offering multiple licensing options. The installers do not ship these libraries. Distributors bundling them should check each module's terms, including [LGPL notices, source availability and user replacement rights](https://www.qt.io/development/open-source-lgpl-obligations).
- The widget imports Omarchy shell components from the installed system (Omarchy package metadata lists MIT). The standalone bundle substitutes its own adapters. Preserve applicable copyright and permission notices if copying MIT-covered shell code.

## Verification artwork

[Orbital Tide](../prototype/verification-4.6/cover.svg) is original artwork created for this project from SVG paths, gradients and geometric shapes. It contains no external images, fonts or linked assets. The SVG, local rasterizations and original project content in the [five replacement screenshots](../prototype/verification-4.6/README.md) may be redistributed under the [MIT License](../LICENSE). Keep the license notice with redistributed copies. The cover was rendered locally with librsvg and supplied to the live player through MPRIS before capture.

The [marketplace preview](../preview.png) is an unchanged copy of the [Orbital Tide refraction capture](../prototype/verification-4.6/strength-1-offset-0.png) covered by the same MIT grant.

Earlier screenshots introduced in `13a098e` and `9ca5545` remain in Git history. Their “Memory Reboot” thumbnail has no documented redistribution permission and is excluded from the MIT grant. Use the replacement files for distribution and promotion.

## Third-party notice for Hyprglass

The optional [popup renderer setup](../prototype/README.md) uses two patches containing upstream source context. Both pinned versions, [0.56](https://github.com/hyprnux/hyprglass/blob/7fc328064c63d9fbaaac8d8204eadf85dcdeae19/LICENSE) and [0.57](https://github.com/hyprnux/hyprglass/blob/309fffbbbbaac5f1c32791594d4e6e2d73d4ceca/LICENSE), carry the following BSD-3-Clause notice. It applies to the upstream Hyprglass material in both patches.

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
