# Package Allowlist — What to Disable vs Keep

## ⛔ Must Keep Enabled (Critical Hardware Packages)

Disabling these will break remote control, Bluetooth, overlays, or settings.

| Package | Reason to Keep |
|---|---|
| `com.jio.doubletaphome.overlay` | Home button double-tap RCU behavior |
| `com.jio.overlay.common` | Common UI overlays (required by settings) |
| `com.jio.remote.btserver` | **Bluetooth remote server** — kills remote if disabled |
| `com.jio.sdk` | Shared SDK — cascades to other Jio system components |
| `com.jio.stb.bluetooth.profile.overlay` | BT profile overlay |
| `com.jio.stb.rcuupdate` | Remote firmware update mechanism |
| `com.jio.stb.settings.provider.overlay` | Settings provider overlay |
| `com.jio.tvsettings.overlay` | TV settings overlay |
| `com.rjil.jiostbsetting` | STB settings provider (ContentProvider for settings) |

---

## ✅ Safe to Disable (Jio Bloat — No Hardware Impact)

Use `adb shell pm disable-user --user 0 <package>` for all of these.

### Jio Media & Entertainment Apps
| Package | App Name |
|---|---|
| `com.jio.media.livetv` | JioTV Live |
| `com.jio.media.jiotvplus` | JioTV+ |
| `com.jio.media.jiobeats` | JioSaavn (old) |
| `com.jio.myjiotv` | MyJio TV |
| `com.jio.yt` | Jio YouTube wrapper |
| `com.jiotv.sonyliv` | SonyLIV (Jio-bundled) |
| `com.jiostb.jiogames` | Jio Games |
| `in.startv.hotstar` | Hotstar (Jio-bundled) |
| `com.suntv.sunnxt` | SunNXT (Jio-bundled) |
| `com.zee5.aosp` | Zee5 (Jio-bundled) |
| `com.etvwin.androidtv` | ETV Win |
| `com.hoichoi.mitv` | Hoichoi |
| `com.netflix.partnertoken` | Netflix partner token |
| `com.jio.stb.catv` | Jio Cable TV |
| `com.jio.bioscopecontentservice` | Jio Bioscope content |

### Jio Voice & AI
| Package | App Name |
|---|---|
| `com.android.app.jio.voiceassist` | **Jio Voice Assistant** ← disabling this fixes Settings crash |
| `com.jio.stb.bot` | Jio STB bot |
| `com.jio.adc.aka` | Jio ADC AKA (AI assistant component) |
| `com.jio.adc.embedded` | Jio ADC Embedded |

### Jio System Services (Safe to Disable)
| Package | Notes |
|---|---|
| `com.jiostb.inactivitytimer` | **Inactivity overlay** ← this is the sleep overlay |
| `com.jio.screensaver` | Jio screensaver (replace with Google Backdrop) |
| `com.jiostb.fti` | First-Time-Install / setup wizard |
| `com.jio.universalsetup` | Universal setup |
| `com.jio.appoptimizer` | Jio app optimizer |
| `com.jio.backgroundscheduler` | Jio background scheduler |
| `com.jio.dialserver` | Jio dial server |
| `com.jio.httpupdate` | Jio HTTP OTA update |
| `com.jio.smartmemorymanager` | Jio RAM manager |
| `com.jio.stbadservice` | Jio ad service |
| `com.jio.stb.remotediagnose` | Remote diagnostics |
| `com.jio.stb.tifextn` | TIF extension |
| `com.jio.stbwidget` | Jio STB widget |
| `com.jio.systemstats` | Jio system stats |
| `com.jio.tr069client` | TR-069 OTA management (ISP remote access) |
| `com.jio.usbupdate` | USB firmware update |
| `com.jio.store` | Jio App Store |
| `com.jio.web` | Jio Browser |
| `com.jio.jiocloudpc` | JioCloud PC |
| `com.jio.jiocall` | JioCall |
| `com.jio.jiopay` | JioPay |
| `com.jio.controlcentre` | Jio Control Centre |
| `com.jio.product.exploremyremote` | "Explore my remote" tutorial |
| `com.jio.profileutility` | Profile utility |
| `com.jio.stb.hotellauncher` | Hotel mode launcher |
| `com.jio.rcuupdate` | Duplicate RCU update (different from `stb.rcuupdate`) |
| `com.jio.myhome.mediasharedmp` | Media share |
| `com.jio.jiosmartsecurityserver` | Security server (can't disable — SecurityException) |
| `com.media.jio.sso.stb` | Jio SSO |
| `com.rjil.jio.stb.commandreceiver` | Command receiver |
| `com.rjil.podlogservice` | Pod log service |
| `com.rjl.mobileremote.receiver` | Mobile remote receiver |
| `com.aksys.jiogamepad` | Jio gamepad |
| `com.omni.sci` | Omni SCI |
| `com.omni.simplesetup` | Omni simple setup |
| `com.inn.nvengineer` | NVEngineer |
| `com.android.talkback` | TalkBack (accessibility, not needed) |
| `com.droidlogic.mictoggle` | Droidlogic mic toggle |
| `com.reverie.swalekh.abctv` | Reverie Swalekh keyboard |
| `com.jio.media.jionewsstb` | Jio News STB |
| `com.iwedia.ui.rjio.launcher.reliance` | Jio FTI launcher (old Reliance one) |

### Packages That Cannot Be Disabled (SecurityException)
| Package | Workaround |
|---|---|
| `com.jio.jiosmartsecurityserver` | Magisk `.replace` file (future) |

---

## ✅ Recommended Replacements

| Jio App | Replacement |
|---|---|
| Jio Voice Assistant | Google Katniss (built-in) |
| Jio Screensaver | Google Backdrop |
| Jio Keyboard (Swarachakra) | Gboard (`com.google.android.inputmethod.latin`) |
| Jio FTI Launcher | CleanYourTV (`com.gathin.tvhome`) |
| Jio App Store | Aurora Store |
