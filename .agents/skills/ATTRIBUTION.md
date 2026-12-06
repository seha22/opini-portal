# Atribusi skill CLI

Salinan skill di folder ini dipasang untuk pekerja CLI proyek (Claude Code, Codex, Antigravity). Satu salinan di `.agents/skills/`; `.claude/skills` dan `.codex/skills` adalah symlink ke sini.

Ditarik pada 2026-12-06. Isi `SKILL.md` dan berkas pendukung dibaca sebelum disalin. Tidak ada skrip yang mengunduh biner atau mengirim data ke luar (satu-satunya skrip: `systematic-debugging/find-polluter.sh`, biseksi tes lokal via `npm test`).

## frontend-design

- Sumber: https://github.com/anthropics/skills/tree/main/skills/frontend-design
- Commit: `c82f95bc9d46711013adb11f692bcd915f559ce0` (2026-12-04)
- Lisensi: Apache License 2.0 (`LICENSE.txt` di folder skill)

## code-review

- Sumber: https://github.com/anthropics/knowledge-work-plugins/tree/main/engineering/skills/code-review
- Commit: `93a4bd1e3f6d2fcdb8a826e036fe4a2c2fa006c6` (2026-12-03)
- Lisensi: Apache License 2.0 (`LICENSE` di folder skill)
- Adaptasi: `CONNECTORS.md` dari `engineering/CONNECTORS.md` disalin ke folder skill, dan tautan di `SKILL.md` diubah dari `../../CONNECTORS.md` menjadi `CONNECTORS.md` supaya tetap valid di tata letak bersama ini.

## requesting-code-review

- Sumber: https://github.com/obra/superpowers/tree/main/skills/requesting-code-review
- Commit: `22f0b463e7a5e579904dd6211a520321035526f7` (v7.0.2, 2026-11-03)
- Lisensi: MIT, Copyright (c) 2025 Jesse Vincent (`LICENSE` di folder skill)

## systematic-debugging

- Sumber: https://github.com/obra/superpowers/tree/main/skills/systematic-debugging
- Commit: `22f0b463e7a5e579904dd6211a520321035526f7` (v7.0.2, 2026-11-03)
- Lisensi: MIT, Copyright (c) 2025 Jesse Vincent (`LICENSE` di folder skill)

## test-driven-development

- Sumber: https://github.com/obra/superpowers/tree/main/skills/test-driven-development
- Commit: `22f0b463e7a5e579904dd6211a520321035526f7` (v7.0.2, 2026-11-03)
- Lisensi: MIT, Copyright (c) 2025 Jesse Vincent (`LICENSE` di folder skill)
