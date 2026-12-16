# GitHub Actions Unsigned Build Setup

Since SideStore/AltStore/LiveContainer re-sign the IPA on-device, **no certificates, no provisioning profiles, no Apple Developer account needed for the build.**

---

## 🎯 One-Time Setup (2 minutes)

### 1. Push to GitHub

```bash
cd l0wra1n
git init
git add .
git commit -m "Initial l0wra1n"
git branch -M main
git remote add origin https://github.com/YOURNAME/l0wra1n.git
git push -u origin main
```

### 2. Enable Actions

- Go to repo → **Actions** tab → "I understand my workflows, go ahead and enable them"

### 3. Build

- Actions → **Build l0wra1n IPA (Unsigned)** → **Run workflow** → `main` branch
- Wait ~5 minutes
- Click the run → **Artifacts** → download `l0wra1n-ipa`

### 4. Install

1. Unzip artifact → get `.ipa`
2. AirDrop to iPhone / upload to Files
3. Open in **SideStore** / **AltStore** / **LiveContainer**
4. App installs with YOUR Apple ID (free 7-day, or 1-year with paid dev)

---

## 📦 What You Get

| Artifact | Use For |
|----------|---------|
| `l0wra1n-YYYYMMDD-HHMM.ipa` | SideStore/AltStore/LiveContainer install |
| GitHub Release (on tag `v*`) | Permanent download link for friends |

---

## 🏷️ Creating Releases

```bash
# Tag a version
git tag v1.0.0
git push origin v1.0.0
```

This triggers:
1. Build unsigned IPA
2. Create GitHub Release with IPA attached
3. Permanent download URL: `https://github.com/YOURNAME/l0wra1n/releases/tag/v1.0.0`

---

## ⚙️ Workflow Details (`.github/workflows/build.yml`)

| Setting | Value |
|---------|-------|
| Runner | `macos-14` (Xcode 16) |
| Code Signing | **Disabled** (`CODE_SIGNING_ALLOWED=NO`) |
| Export Method | `development` (unsigned) |
| Artifact Retention | 30 days |
| Release Trigger | Tags matching `v*` |

---

## 🔧 Customization

### Change Bundle ID

Edit `Package.swift`:
```swift
.executableTarget(
    name: "l0wra1nApp",
    dependencies: ["l0wra1nCore"],
    path: "Sources/l0wra1nUI",
    plist: [
        "CFBundleIdentifier": "com.yourname.l0wra1n",  // Change this
        ...
    ]
)
```

### Add Info.plist (Recommended)

Create `Sources/l0wra1nUI/Info.plist`:
```xml
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
    <key>CFBundleIdentifier</key><string>com.yourname.l0wra1n</string>
    <key>CFBundleDisplayName</key><string>l0wra1n</string>
    <key>CFBundleVersion</key><string>1</string>
    <key>CFBundleShortVersionString</key><string>1.0</string>
    <key>MinimumOSVersion</key><string>16.0</string>
</dict>
</plist>
```

### Auto-Increment Build Number

Add to workflow before "Build Archive":
```yaml
- name: Set Build Number
  run: |
    BUILD_NUM=$(date +%Y%m%d%H%M)
    sed -i '' "s/CFBundleVersion.*/CFBundleVersion\\n\\t<string>$BUILD_NUM<\\/string>/" Sources/l0wra1nUI/Info.plist
```

---

## 🐛 Troubleshooting

| Issue | Fix |
|-------|-----|
| `Archive failed` | Check Actions log — usually SPM resolution or Swift compile error |
| `IPA not found` | Build succeeded but export failed — check `ExportOptions.plist` generation in log |
| `App won't install` | Ensure iPhone iOS is 16.0–27.3 RC; try SideStore vs AltStore vs LiveContainer |
| `Sandbox escape fails` | iOS version outside hotd0g range (15–27.3 RC) |
| `Workflow not running` | Actions not enabled; or push to `main` branch |

---

## 💡 Why Unsigned Works

```
Your Mac (or GitHub Actions)
    │
    ▼
Unsigned IPA (no cert, no profile)
    │
    ▼ Transfer
Your iPhone + SideStore/AltStore/LiveContainer
    │
    ▼ Re-signs with YOUR Apple ID cert (free 7-day / 1-year paid)
    │
    ▼ Installs as "Developer App"
    │
    ▼ Trust in Settings → General → VPN & Device Management
    │
    ▼ Runs l0wra1n → hotd0g sandbox escape → customizes SpringBoard
```

**The sideloading app handles ALL signing.** GitHub Actions just builds the raw binary.

---

## 🚀 That's It!

No certificates, no profiles, no Team ID, no annual fee for building.

**Push → Actions → Download IPA → Sideload → Theme your iPhone 14 like 2009.** 🎨