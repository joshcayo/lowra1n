# l0wra1n 🎨

> **A 2009-style iOS customization tool** — themes, wallpapers, icon packs with that sweet skeuomorphic leather-and-brushed-metal aesthetic.

Built on **hotd0g** sandbox escape (iOS 15–27.3 RC) — userspace only, no kernel exploit, no jailbreak needed.

## ✨ Features

| Feature | Status |
|---------|--------|
| **Custom app icons** — pick photo → auto square crop → apply per app | ✅ |
| **Per-app backup/restore** — original icons auto-backed up, restore single or all | ✅ |
| **Full layout backup** — IconState.plist + IconCache + metadata | ✅ |
| **Icon packs** — download & apply ZIP themes | ✅ |
| **Wallpaper setter** — home/lock/both | ✅ |
| **2009 skeuomorphic UI** — leather, stitching, brushed metal, glossy buttons | ✅ |
| **SideStore/AltStore/LiveContainer install** | ✅ |
| **No kernel, no jailbreak, no brick risk** | ✅ |

> **Note on "hiding" apps:** Sandbox escape can't hide app icons from SpringBoard (needs kernel tweak). You *can* replace icons with transparent/blank ones or move apps via IconState.plist.

## 📱 Requirements

- **iPhone 14** (A16) on **iOS 16.0–27.3 RC** (hotd0g range)
- **SideStore** / **AltStore** / **LiveContainer** on device
- **No Mac needed** — GitHub Actions builds unsigned IPA for free
- **No Apple Developer account needed** for sideloading (free 7-day via AltStore/SideStore)

## 🚀 Quick Start (No Mac — GitHub Actions)

### 1. Push to GitHub

```bash
git init
git add .
git commit -m "Initial l0wra1n"
git branch -M main
git remote add origin https://github.com/YOURNAME/l0wra1n.git
git push -u origin main
```

### 2. Get Unsigned IPA from Actions

1. Go to **Actions** tab in your GitHub repo
2. Click **"Build l0wra1n IPA (Unsigned)"** → **Run workflow**
3. Wait ~5 min → download **l0wra1n-ipa** artifact
4. Unzip → transfer `.ipa` to iPhone (AirDrop, Files, etc.)

### 3. Install & Use

1. Open IPA in **SideStore** / **AltStore** / **LiveContainer**
2. App installs with YOUR Apple ID (free 7-day / 1-year paid dev)
3. Trust in **Settings → General → VPN & Device Management**
4. Open **l0wra1n** → allow sandbox escape → **Themes** → pull to refresh → apply!

---

## 🖥️ Local Build (If You Have Mac/Hackintosh)

### Unsigned (for SideStore/AltStore/LiveContainer)

```bash
cd l0wra1n
./build.sh unsigned
# Output: build/l0wra1n-YYYYMMDD-HHMM-unsigned.ipa
```

### Signed (Direct Install via Xcode/Configurator)

```bash
cd l0wra1n
# Edit ExportOptions.plist with your Team ID
sed -i '' 's/YOUR_TEAM_ID/XXXXXXXXXX/' ExportOptions.plist
./build.sh signed
```

### 3. Use It

1. Open **l0wra1n** on iPhone
2. Grant sandbox escape permission (first run)
3. **Themes** tab → pull to refresh → download a pack
4. Tap pack → **Apply** → auto-resprings
5. Enjoy your 2009 icons! 🎉

## 🎨 Creating Icon Packs

### Pack Structure (ZIP)

```
your-pack.zip
├── icons.json          # bundleID → filename mapping
├── meta.json           # pack metadata
├── icons/              # PNG icons (@2x/@3x)
│   ├── phone.png
│   ├── safari.png
│   └── ...
└── wallpapers/         # Optional wallpapers
    ├── home.jpg
    └── lock.jpg
```

### icons.json

```json
{
  "com.apple.mobilephone": "phone.png",
  "com.apple.mobilesafari": "safari.png",
  "com.apple.mobilemail": "mail.png",
  ...
}
```

### meta.json

```json
{
  "id": "your-pack-id",
  "name": "Your Pack Name",
  "author": "you",
  "version": "1.0",
  "installedDate": "2026-12-15T00:00:00Z",
  "iconCount": 30,
  "wallpaperCount": 2,
  "localPath": ""
}
```

### Icon Specs

| Size | Scale | Filename |
|------|-------|----------|
| 120×120 | @2x | `icon.png` |
| 180×180 | @3x | `icon@3x.png` (optional) |

**Tip:** Use `@2x` only — SpringBoard upscales. 120×120 PNG works for all iPhone 14 icons.

### Host Packs

1. Upload ZIP to CDN/GitHub Releases
2. Add to your `ThemeManifest.json` (see example)
3. Host manifest at a raw URL (GitHub Pages, Netlify, etc.)
4. Set manifest URL in l0wra1n **Settings** tab

## 🔧 How It Works

```
l0wra1n
├── hotd0g sandbox escape (Obj-C)
│   ├── siriactionsd XPC → bookmark resolution (no access check)
│   └── PhotosFileProvider path traversal + fsgetpath
├── SpringBoardFS (Swift)
│   ├── IconCache/ read/write
│   ├── Wallpaper/ read/write
│   └── IconState.plist read/write
├── IconPackManager
│   ├── Manifest fetch → ZIP download → extract
│   └── Apply icons/wallpapers via SpringBoardFS
└── 2009 UI (SwiftUI + custom gradients/textures)
```

**No kernel, no AMFI patch, no rootfs, no tweaks.** Pure userspace customization.

## 📂 Project Structure

```
l0wra1n/
├── Package.swift                    # SPM package
├── ExportOptions.plist              # IPA export config
├── ThemeManifest.json               # Example manifest
├── build.sh                         # Build script
├── SamplePack/                      # Template icon pack
│   ├── icons.json
│   ├── meta.json
│   ├── icons/
│   └── wallpapers/
├── Sources/
│   ├── l0wra1nCore/
│   │   ├── Hotd0gBridge.swift       # Swift wrapper
│   │   ├── Hotd0gBridge.m           # Obj-C exploit impl
│   │   ├── Hotd0gBridge.h           # Obj-C headers
│   │   ├── l0wra1nCore-Bridging-Header.h
│   │   ├── SpringBoardFS.swift      # IconCache/Wallpaper/IconState
│   │   └── IconPackManager.swift    # Download/apply packs
│   └── l0wra1nUI/
│       ├── l0wra1nApp.swift         # App entry
│       ├── ContentView.swift        # Main UI (tabs, screens)
│       └── Theme2009.swift          # 2009 skeuomorphic theme system
```

## ⚠️ Legal & Ethics

- **GPL-3.0** — derivative of hotd0g (lostfnm) and worse_query (forcequitOS)
- **Source must be public** if you distribute
- **Credit:** lostfnm (hotd0g), forcequitOS (worse_query)
- **No piracy** — don't bundle paid themes/icons without license
- **Not a jailbreak** — don't claim kernel access, tweaks, or rootfs

## 🐛 Troubleshooting

| Issue | Fix |
|-------|-----|
| "Sandbox escape failed" | iOS version not in 15–27.3 RC range |
| "IconCache not found" | Escape didn't work — restart app |
| Icons don't change | Respring manually: killall SpringBoard |
| "Manifest fetch failed" | Check URL in Settings; must be raw JSON |
| Build fails | Update Team ID in ExportOptions.plist |

## 🙏 Credits

- **hotd0g** — lostfnm ([github.com/lostfnm/hotd0g](https://github.com/lostfnm/hotd0g))
- **worse_query** — forcequitOS ([github.com/forcequitOS/worse_query](https://github.com/forcequitOS/worse_query))
- **Facet** — huami1314 ([github.com/huami1314/Facet](https://github.com/huami1314/Facet)) — inspiration

## 📄 License

GPL-3.0 — see [LICENSE](LICENSE)

---

**Made with 💚 for the 2009 aesthetic.**  
*Now go make your iPhone 14 look like it's 2009 again.*