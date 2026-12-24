# Guia de Publicação — Modern SysMonitor v2 (GitHub & KDE Store)

Este documento reúne o passo a passo e os textos prontos para publicar a **v2.0.0** no **GitHub** e na **KDE Store (`store.kde.org`)**, mantendo a v1.1 intacta.

---

## 1. Publicação no GitHub

### Passo 1: Revisar e commitar a pasta `v2/`
A versão 1.1 na raiz permanece intacta. Para enviar a v2 ao repositório `joaogabrielmedeiros/kde_plasma_widgets`:

```bash
git status
git add v2/
git commit -m "feat(v2): adiciona Modern SysMonitor v2.0.0 com suporte NVIDIA/AMD/Intel, configurações nativas e correções de segurança"
git push origin main
```

*(Nota: `.gitignore` da raiz ignora `*.plasmoid`, o que é recomendado para o Git — o arquivo `.plasmoid` deve ser anexado na **GitHub Release**, não versionado no histórico binário do Git.)*

### Passo 2: Criar Tag e GitHub Release (`v2.0.0`)
```bash
git tag -a v2.0.0 -m "Modern SysMonitor v2.0.0"
git push origin v2.0.0
```

Na página **Releases -> Draft a new release** do GitHub:
- **Tag**: `v2.0.0`
- **Release title**: `Modern SysMonitor v2.0.0`
- **Anexo (Asset)**: faça upload de `v2/org.kde.plasma.sysmonitor.modern.v2.plasmoid`
- **Descrição**: copie a seção `[2.0.0]` de `v2/CHANGELOG.md`.

---

## 2. Publicação no KDE Store (`store.kde.org`)

Acesse [https://store.kde.org/](https://store.kde.org/) -> faça login -> **Add Product** (ou **Edit Product -> Files** se for atualizar um produto existente).

### Campos recomendados
- **Product Name**: `Modern SysMonitor v2`
- **Category**: `Plasma 6 Widgets` (ou `Plasma 6 Applets`)
- **License**: `GPL v2` (`GPL-2.0-or-later`)
- **Version**: `2.0.0`
- **Source / Homepage URL**: `https://github.com/joaogabrielmedeiros/kde_plasma_widgets`
- **Bug Tracker / Issues URL**: `https://github.com/joaogabrielmedeiros/kde_plasma_widgets/issues`
- **Tags**: `plasma6, system-monitor, cyberpunk, glassmorphism, gpu, nvidia, amd, intel, cpu, ram, network, widget`
- **Preview Image**: faça upload de `v2/monitor.png` (dica: se quiser, tire um print extra mostrando a nova janela de Configurações aberta ao lado do widget!).
- **Arquivo para upload (Files)**: `v2/org.kde.plasma.sysmonitor.modern.v2.plasmoid`

### Resumo pronto (Summary / Description para `store.kde.org`)

```markdown
A sleek, glassmorphic system monitor widget for KDE Plasma 6 featuring real-time Network, CPU, RAM, GPU, and VRAM telemetry.

What's new in v2.0.0:
- Full multi-vendor GPU support: NVIDIA (nvidia-smi), AMD (amdgpu/radeon sysfs), and Intel (i915/xe hardware RC6/gtidle utilization + Intel Arc VRAM + iGPU shared RAM detection).
- Native KDE Plasma 6 Configuration Dialog accessible directly from the header gear button (polling interval, °C/°F, toggle individual cards, GPU vendor & index, network interface filter, custom title, accent color picker, glassmorphic opacity, and corner radius).
- Hardened stateless security architecture: zero /tmp state files, isolated Python execution (/usr/bin/python3 -I), strict POSIX quoting, subprocess timeouts, and zero telemetry.
- Side-by-side compatible with v1.1 (uses plugin ID org.kde.plasma.sysmonitor.modern.v2).

Requirements: KDE Plasma 6.0+, Python 3. Optional: nvidia-smi for NVIDIA GPUs. No extra packages required for AMD or Intel GPUs.
```

### Checklist pré-publicação
- [x] `metadata.json` válido com `KPackageStructure: Plasma/Applet` e `X-Plasma-API-Minimum-Version: 6.0`
- [x] `LICENSE` completo com texto oficial `GPL-2.0-or-later`
- [x] `README.md` e `CHANGELOG.md` atualizados
- [x] Sem arquivos temporários, `__pycache__` ou `.git` dentro do `.plasmoid`
- [x] Coletor `data.py` testado para NVIDIA, AMD e Intel em modo isolado (`python3 -I`)
- [x] Versão 1.1 na raiz preservada intacta
